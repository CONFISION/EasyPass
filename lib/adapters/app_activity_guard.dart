/// 外部 Activity（系统文件选择器 / 分享面板等）期间的活动守卫。
///
/// 移动端 [VaultLifecycleLock] 会在 App 进入 paused 时锁库；但系统文件选择器
/// 也会让宿主 Activity 短暂 paused，这不是用户离开，锁库会把正在选文件的用户
/// 直接踢回锁屏，选完文件回来发现保险库已经锁了。文件选择等"已知会 pause"的
/// 调用用 [run] 包住，生命周期回调据此跳过这一次暂停锁。
///
/// 用静态计数器而不是布尔值：文件选择可能嵌套（例如系统回调里又触发一次），
/// 只有最外层退出后 [isExpectingPause] 才恢复 false。
class AppActivityGuard {
  AppActivityGuard._();

  static int _pending = 0;

  /// 当前是否处于"预期内的 pause"窗口。
  static bool get isExpectingPause => _pending > 0;

  /// 执行 [action]；期间 [isExpectingPause] 为 true，结束后恢复。
  ///
  /// finally 保证 action 抛异常时计数也能回退，不会把 App 永久留在
  /// "不锁库"的状态。
  static Future<T> run<T>(Future<T> Function() action) async {
    _pending++;
    try {
      return await action();
    } finally {
      _pending--;
    }
  }
}
