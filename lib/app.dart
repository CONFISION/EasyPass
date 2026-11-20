import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'adapters/app_activity_guard.dart';
import 'adapters/local_vault_api.dart';
import 'client/api_providers.dart';
import 'core/constants/app_constants.dart';
import 'features/auth/screens/lock_screen.dart';
import 'features/auth/screens/set_master_password_screen.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/desktop_autostart/desktop_autostart.dart';
import 'features/generator/screens/generator_screen.dart';
import 'features/health/screens/health_screen.dart';
import 'features/settings/providers/font_settings_provider.dart';
import 'features/settings/providers/theme_provider.dart';
import 'features/settings/screens/agent_audit_screen.dart';
import 'features/settings/screens/settings_screen.dart';
import 'features/settings/widgets/agent_approval_host.dart';
import 'features/vault/screens/add_edit_entry_screen.dart';
import 'features/vault/screens/entry_detail_screen.dart';
import 'features/vault/screens/trash_screen.dart';
import 'features/vault/screens/vault_screen.dart';
import 'l10n/app_localizations.dart';

/// Selected UI locale; `null` follows the system language.
final localeProvider = StateProvider<Locale?>((ref) => null);

/// Autostart coordinator (Windows: managed by the installer, so the settings
/// toggle reports `unsupported`).
final autostartCoordinatorProvider = Provider<AutostartCoordinator>(
  (ref) => const AutostartCoordinator(),
);

final _routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: authState.isLocked ? '/lock' : '/vault',
    redirect: (context, state) {
      final currentAuth = ref.read(authProvider);
      final isLocked = currentAuth.isLocked;
      final isFirstRun = currentAuth.isFirstRun;
      final isLoading = currentAuth.isLoading;
      final isOnLock = state.matchedLocation == '/lock';
      final isOnSetPassword = state.matchedLocation == '/set-master-password';

      // Still determining auth state
      if (isLoading) return null;

      // First run: must set master password
      if (isFirstRun && !isOnSetPassword) return '/set-master-password';

      // Not first run and locked: must unlock
      if (!isFirstRun && isLocked && !isOnLock) return '/lock';

      // Unlocked but on lock/set-password pages: go to the vault
      if (!isFirstRun && !isLocked && (isOnLock || isOnSetPassword)) {
        return '/vault';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/lock', builder: (context, state) => const LockScreen()),
      GoRoute(
        path: '/set-master-password',
        builder: (context, state) => const SetMasterPasswordScreen(),
      ),
      GoRoute(path: '/vault', builder: (context, state) => const VaultScreen()),
      GoRoute(
        path: '/vault/add',
        builder: (context, state) => const AddEditEntryScreen(),
      ),
      GoRoute(
        path: '/vault/edit/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return AddEditEntryScreen(entryId: id);
        },
      ),
      GoRoute(
        path: '/vault/entry/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return EntryDetailScreen(entryId: id);
        },
      ),
      GoRoute(
        path: '/vault/trash',
        builder: (context, state) => const TrashScreen(),
      ),
      GoRoute(
        path: '/vault/agent-audit',
        builder: (context, state) => const AgentAuditScreen(),
      ),
      GoRoute(
        path: '/generator',
        builder: (context, state) => const GeneratorScreen(),
      ),
      GoRoute(
        path: '/health',
        builder: (context, state) => const HealthScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

/// 用户活动 → 核心会话续期。
///
/// 空闲锁定的权威在**核心**（`SessionDomains`）：UI 只负责把"用户还在动"
/// 告诉它。没有这一层，用户停在"不读数据"的页面（生成器、设置页）时，
/// 核心会在用户正在操作时把库锁掉。
///
/// 节流到 20 秒一次：远小于最短的自动锁定时间（1 分钟），又不会让每次
/// 指针移动都发一个请求。
class _ActivityTouchHost extends ConsumerStatefulWidget {
  const _ActivityTouchHost({required this.child});

  final Widget child;

  @override
  ConsumerState<_ActivityTouchHost> createState() => _ActivityTouchHostState();
}

class _ActivityTouchHostState extends ConsumerState<_ActivityTouchHost> {
  static const Duration _minInterval = Duration(seconds: 20);

  DateTime _lastTouch = DateTime.fromMillisecondsSinceEpoch(0);

  void _touch() {
    final now = DateTime.now();
    if (now.difference(_lastTouch) < _minInterval) return;
    _lastTouch = now;
    // 失败无所谓：核心没起来时，下一次真实动作会触发重连/拉起。
    unawaited(ref.read(authProvider.notifier).touchActivity());
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      onPointerMove: (_) => _touch(),
      child: widget.child,
    );
  }
}

/// 移动端生命周期锁：退到后台立刻锁库，界面销毁时释放单进程 API。
///
/// 桌面**不包这一层**：桌面的钥匙在核心进程里，锁库由核心空闲计时器与
/// `windows/runner` 的"关窗即锁"负责，UI 进程根本没有钥匙可清。
///
/// paused 在弹系统对话框（权限、生物识别、系统文件选择器）时也会触发。
/// 文件选择等"已知会暂停"的调用方用 `AppActivityGuard.run` 包住，可以跳过
/// **一次**暂停锁；但这个豁免有上限：超过 [externalActivityGrace] 仍没回到
/// 前台，就当作真的离开，照常锁库 —— 否则用户从文件选择器按 Home 出去，
/// 保险库会一直保持解锁。
class VaultLifecycleLock extends ConsumerStatefulWidget {
  const VaultLifecycleLock({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<VaultLifecycleLock> createState() => _VaultLifecycleLockState();
}

class _VaultLifecycleLockState extends ConsumerState<VaultLifecycleLock> {
  /// "预期内暂停"的最大豁免时长。系统文件选择器停留超过这个时间还没回来，
  /// 就认为用户真的离开了（例如在 picker 里按 Home 去干别的）。
  static const Duration externalActivityGrace = Duration(seconds: 60);

  late final AppLifecycleListener _listener;
  Timer? _graceTimer;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onPause: _lockVault,
      onResume: _cancelGraceTimer,
      onDetach: _disposeVault,
    );
  }

  void _lockVault() {
    // 系统文件选择器等外部 Activity 会让 App paused，这不是用户离开。
    // 文件选择调用方用 AppActivityGuard.run 包住，期间本次暂停不立即锁；
    // 但只豁免 externalActivityGrace，超时仍会锁（见类注释）。
    if (AppActivityGuard.isExpectingPause) {
      _graceTimer?.cancel();
      _graceTimer = Timer(externalActivityGrace, _forceLock);
      return;
    }
    _forceLock();
  }

  void _cancelGraceTimer() {
    _graceTimer?.cancel();
    _graceTimer = null;
  }

  void _forceLock() {
    _graceTimer = null;
    // 锁失败说明会话本身已不可用；下一次读写会按锁定态重新处理。
    unawaited(ref.read(vaultApiProvider).lock());
  }

  void _disposeVault() {
    final api = ref.read(vaultApiProvider);
    // 只有单进程实现需要显式关库；桌面实现（CoreVaultApi）的进程生命周期
    // 归核心自己管，这里不能误伤。
    if (api is LocalVaultApi) {
      unawaited(api.dispose());
    }
  }

  @override
  void dispose() {
    _cancelGraceTimer();
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class EasyPassApp extends ConsumerWidget {
  const EasyPassApp({super.key});

  /// 全局提示气泡样式（public：测试据此断言"贴底"的配置）。
  ///
  /// 为什么改：默认的底部横条会**盖住侧边栏底部的回收站入口**；这台 Flutter
  /// 里带 action 的 `SnackBar` 还默认 `persist: true`（撤销条永不消失）。
  /// 这里统一做成"浮起的圆角泡泡"：只有 380 宽、水平居中、贴底仅 8px，
  /// 在最小窗口（900）下也碰不到 248px 的侧边栏；配合各调用点的 duration，
  /// 消息会自己收回去，不再挡操作。
  static const SnackBarThemeData snackBarTheme = SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    width: 380,
    // 只留一点点贴底间距：用户嫌 20 太"飘"，气泡要压在底边上方一点点。
    insetPadding: EdgeInsets.fromLTRB(0, 0, 0, 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    ),
    elevation: 6,
    dismissDirection: DismissDirection.horizontal,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(_routerProvider);
    final locale = ref.watch(localeProvider);
    final fontSetting = ref.watch(fontFamilyProvider);
    final fontFamily = _resolveFontFamily(fontSetting.valueOrNull);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'EasyPass',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: fontFamily,
        snackBarTheme: snackBarTheme,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        fontFamily: fontFamily,
        snackBarTheme: snackBarTheme,
      ),
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      // 首次启动的浏览器集成提示与"二次启动抬窗"监听都只服务于 Linux 移植版，
      // 本分支已移除（见 `linux` 分支）；Windows 的宿主注册由安装器负责、单实例由
      // 原生 Mutex 闸门负责，UI 侧不需要再挂任何 Host。
      builder: (context, child) {
        final content = AgentApprovalHost(
          child: _ActivityTouchHost(child: child ?? const SizedBox.shrink()),
        );
        // 桌面直接返回 child，生命周期锁只在移动端生效。
        if (!Platform.isAndroid && !Platform.isIOS) return content;
        return VaultLifecycleLock(child: content);
      },
    );
  }

  /// Resolve the user's font setting into a `fontFamily` value:
  /// `null` falls back to the bundled [AppConstants.defaultFontFamily],
  /// the special `system` option maps to `null` (platform default), and
  /// any other value (including `monospace` or a custom family name) is
  /// passed through to the text engine.
  static String? _resolveFontFamily(String? setting) {
    if (setting == null || setting.isEmpty) {
      return AppConstants.defaultFontFamily;
    }
    if (setting == AppConstants.systemFontOption) {
      return null;
    }
    return setting;
  }
}

