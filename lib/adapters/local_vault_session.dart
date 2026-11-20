// 命名参数映射到私有字段（与 core_service 同款）。
// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:typed_data';

/// 单进程模式下的保险库会话：**只有一把钥匙**。
///
/// 桌面版的 [SessionDomains] 维护 ui / bridge / agent 三个域（浏览器扩展与智能体
/// 各持一份密钥副本）。手机版没有扩展、没有 MCP，只需要一个解锁态 —— 但事件语义
/// 与 ui 域保持一致（unlocked / locked），这样 AuthNotifier 那套 UI 逻辑不用改。
///
/// 密钥纪律：
/// - unlock 存的是**副本**，不与调用方的缓冲共享（与桌面核心 VaultSession._wipe 同源）；
/// - lock 把缓冲**原地填零**再丢弃引用；
/// - 空闲计时器到点即自锁，等价于桌面核心的 ui 域自动锁定。
class LocalVaultSession {
  LocalVaultSession({required Duration idleTimeout})
      : _idleTimeout = idleTimeout;

  final StreamController<String> _events = StreamController<String>.broadcast();

  Duration _idleTimeout;
  Uint8List? _key;
  Timer? _idleTimer;
  DateTime? _deadline;
  bool _disposed = false;

  /// 会话事件：unlocked / locked（与核心 ui 域同形）。
  Stream<String> get events => _events.stream;

  bool get isUnlocked => _key != null;

  /// 当前钥匙。**只给仓储的 keyReader 用**，不要外传、不要打印。
  Uint8List? get key => _key;

  Duration get idleTimeout => _idleTimeout;

  /// 距空闲自动锁定还剩多久；已锁定或未设超时返回 null。
  Duration? get remaining {
    if (_key == null) return null;
    final deadline = _deadline;
    if (deadline == null) return null;
    final left = deadline.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  void setIdleTimeout(Duration timeout) {
    _idleTimeout = timeout;
    if (_key != null) _armTimer();
  }

  void unlock(Uint8List key) {
    final previous = _key;
    if (previous != null) previous.fillRange(0, previous.length, 0);
    _key = Uint8List.fromList(key);
    _armTimer();
    _emit('unlocked');
  }

  void lock() {
    _idleTimer?.cancel();
    _idleTimer = null;
    _deadline = null;
    final key = _key;
    _key = null;
    if (key != null) key.fillRange(0, key.length, 0);
    _emit('locked');
  }

  /// 用户还有动作：续期空闲计时器（等价于核心的 touchActivity）。
  void touch() {
    if (_key == null) return;
    _armTimer();
  }

  void _armTimer() {
    _idleTimer?.cancel();
    if (_idleTimeout <= Duration.zero) {
      _idleTimer = null;
      _deadline = null;
      return;
    }
    _deadline = DateTime.now().add(_idleTimeout);
    _idleTimer = Timer(_idleTimeout, lock);
  }

  void _emit(String event) {
    if (_disposed) return;
    _events.add(event);
  }

  Future<void> dispose() async {
    _disposed = true;
    _idleTimer?.cancel();
    // dispose 时不广播：调用方已经在拆界面，再发 locked 会撞上已关闭的 Provider。
    final key = _key;
    _key = null;
    if (key != null) key.fillRange(0, key.length, 0);
    await _events.close();
  }
}
