import 'dart:io';

import 'package:flutter/services.dart';
import 'package:meta/meta.dart' show visibleForTesting;

/// 与 `MainActivity.configureFlutterEngine` 注册的通道同名。
///
/// 单进程模式下数据目录由宿主给出：没有核心进程，也不引入 path_provider
/// 依赖（依赖清单里本来就没有它）。
const MethodChannel _pathsChannel = MethodChannel('com.easypass.app/paths');

/// 解析 Android 的 App 私有数据目录；非 Android 返回 null。
///
/// 为什么 fail closed：库文件（含密钥校验材料）只能落在 App 私有目录。
/// 空路径、通道缺失、原生报错都意味着"当前位置不可信"——回退到 exe 目录
/// 或临时目录会让数据库落到不可写/会被系统清理的位置，下次启动就像保险库
/// 凭空消失。所以这里一律抛 [StateError] 让启动路径明确失败。
///
/// [debugForceAndroid] 只给测试用：测试跑在 Windows 上，需要在不改
/// `Platform.isAndroid`（只读）的前提下覆盖平台判断。
Future<Directory?> resolveAndroidDataDirectory({
  @visibleForTesting bool? debugForceAndroid,
}) async {
  final isAndroid = debugForceAndroid ?? Platform.isAndroid;
  if (!isAndroid) return null;

  String? path;
  try {
    path = await _pathsChannel.invokeMethod<String>('getDataDirectory');
  } on MissingPluginException catch (error) {
    throw StateError(
      'Android 数据目录通道不可用（MissingPluginException）：$error',
    );
  } on PlatformException catch (error) {
    throw StateError(
      'Android 数据目录读取失败（PlatformException ${error.code}）：'
      '${error.message}',
    );
  }

  if (path == null || path.trim().isEmpty) {
    throw StateError('Android 数据目录为空：getDataDirectory 未返回有效路径');
  }
  return Directory(path);
}
