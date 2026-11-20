import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// UI 侧的安全剪贴板：移动端写入后定时"盲清"，桌面端保持只写不清。
///
/// 为什么移动端要自动清空：密码类内容留在系统剪贴板里，任何拿到剪贴板的
/// 应用（包括用户后来才打开的应用）都可能读到。45 秒足够用户切到目标应用
/// 完成粘贴，又不会让明文在剪贴板里过夜；这是安全性与可用性的折中。
///
/// 为什么是"盲清"而不是先读回剪贴板确认内容：Android 12+ 在应用读取剪贴板
/// 时会弹出系统提示（"EasyPass 已粘贴..."），每次复制都读一次会把普通复制
/// 变成吓人的系统事件。这里只在到点时无条件写空串，不读取、不比较；代价是
/// 期间用户复制的其他内容也会被一起清掉。这与 Bitwarden 的策略一致：
/// 用一段有限的时间窗换取"敏感值不长期停留"，45 秒足够切到目标应用粘贴。
class SecureClipboard {
  SecureClipboard._();

  /// 当前复制操作的代号。计时器回调只在代号仍是最新时才清空，防止
  /// "第一次复制的 45s 计时器"把第二次复制的内容提前清掉。
  static int _generation = 0;

  /// 当前挂起的清空计时器（仅移动端会创建）。
  static Timer? _clearTimer;

  /// 写入剪贴板；移动端在 [clearAfter] 后自动清空，桌面端只写入。
  ///
  /// 桌面（Windows）没有自动清空：系统剪贴板历史 / 密码管理器依赖剪贴板
  /// 内容，主动清空会破坏既有行为；移动端才有明确的"临时粘贴"使用场景。
  static Future<void> copySecret(
    String text, {
    Duration clearAfter = const Duration(seconds: 45),
  }) {
    return _copy(
      text,
      clearAfter: clearAfter,
      // 先判断 kIsWeb，再读 Platform：只有真正的移动端 App 才走自动清空分支。
      mobile: !kIsWeb && (Platform.isAndroid || Platform.isIOS),
    );
  }

  /// 测试专用：强制走移动端分支，让 Windows 上的单测也能覆盖计时逻辑。
  @visibleForTesting
  static Future<void> copySecretForTest(
    String text, {
    Duration clearAfter = const Duration(seconds: 45),
    bool forceMobile = true,
  }) {
    return _copy(
      text,
      clearAfter: clearAfter,
      mobile: forceMobile,
    );
  }

  /// 测试清理：取消挂起的计时器，避免上一条用例的 Timer 泄漏到下一条。
  @visibleForTesting
  static void resetForTest() {
    _generation++;
    _clearTimer?.cancel();
    _clearTimer = null;
  }

  static Future<void> _copy(
    String text, {
    required Duration clearAfter,
    required bool mobile,
  }) async {
    await Clipboard.setData(ClipboardData(text: text));

    // 每次复制都推进代号并取消旧计时器：连续复制两次时，只有第二次的
    // 45s 计时器能生效，旧回调即使已经在事件队列里也会因代号过期而退出。
    final generation = ++_generation;
    _clearTimer?.cancel();
    _clearTimer = null;

    if (!mobile) return;

    _clearTimer = Timer(clearAfter, () {
      if (generation != _generation) return;
      // 不读剪贴板，直接写空串（见类文档里对 Android 12+ 系统提示的说明）。
      unawaited(Clipboard.setData(const ClipboardData(text: '')));
    });
  }
}

/// 顶层快捷入口：与 [SecureClipboard.copySecret] 等价。
Future<void> copySecret(
  String text, {
  Duration clearAfter = const Duration(seconds: 45),
}) {
  return SecureClipboard.copySecret(text, clearAfter: clearAfter);
}

/// 顶层测试入口：与 [SecureClipboard.copySecretForTest] 等价。
@visibleForTesting
Future<void> copySecretForTest(
  String text, {
  Duration clearAfter = const Duration(seconds: 45),
  bool forceMobile = true,
}) {
  return SecureClipboard.copySecretForTest(
    text,
    clearAfter: clearAfter,
    forceMobile: forceMobile,
  );
}
