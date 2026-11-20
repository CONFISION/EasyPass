import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/biometric_provider.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _biometricEnrolled = false;

  /// 生物识别优先模式：默认不展开主密码表单，主密码作为第二选择。
  bool _showPasswordForm = false;

  /// 自动弹指纹只弹一次：用户取消后不应该每次 rebuild 都再弹。
  bool _autoPrompted = false;

  @override
  void initState() {
    super.initState();
    // 不阻塞首帧：先渲染密码表单。探测到已启用生物识别后切到"指纹优先"，
    // 并自动拉起一次 BiometricPrompt。
    _loadBiometricEnrollment();
  }

  Future<void> _loadBiometricEnrollment() async {
    final controller = ref.read(biometricUnlockProvider);
    if (controller == null) return;
    try {
      final enrolled = await controller.isEnrolled;
      if (!mounted || !enrolled) return;
      setState(() {
        _biometricEnrolled = true;
        _showPasswordForm = false;
      });
      _autoPromptBiometric();
    } catch (_) {
      // 探测失败按未录入处理：主密码解锁永远可用，不能因此挡住表单。
    }
  }

  /// 打开应用就默认走指纹：只在首次探测成功时自动弹一次。
  void _autoPromptBiometric() {
    if (_autoPrompted || !mounted) return;
    _autoPrompted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_biometricEnrolled || _showPasswordForm) return;
      _unlockWithBiometric(auto: true);
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() => _isLoading = true);

    final success = await ref
        .read(authProvider.notifier)
        .unlock(_passwordController.text);

    if (mounted) {
      setState(() => _isLoading = false);
      if (!success) {
        _passwordController.clear();
      }
    }
  }

  /// 生物识别解锁：成功时不需要手动跳转，核心会广播 session unlocked，
  /// authProvider / 路由会自己切回保险库。
  ///
  /// [auto] 为 true 表示这是"打开应用自动弹"的那次：用户取消/失败时**不弹**
  /// SnackBar（刚打开就被红条骂一句很吵），保留按钮让他重试或改用主密码。
  Future<void> _unlockWithBiometric({bool auto = false}) async {
    final controller = ref.read(biometricUnlockProvider);
    if (controller == null) return;

    setState(() => _isLoading = true);
    var success = false;
    try {
      success = await controller.unlock();
    } catch (_) {
      success = false;
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
    if (!success && !auto) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).biometricUnlockFailed)),
      );
    }
  }

  Future<void> _retryStorage() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(authProvider.notifier).retryInitialState();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _exitApp() {
    // Closing the only window on Linux GTK ends the process; on Windows the
    // runner main.cpp handles WM_CLOSE the same way. Using [exit] is the
    // last-resort path explicitly requested by the "secure storage
    // unavailable" recovery UI: the user has acknowledged that no recovery
    // is possible in this session, and there is nothing left for the app
    // to do but terminate.
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final biometricController = ref.watch(biometricUnlockProvider);
    final l10n = AppLocalizations.of(context);
    final errorMessage = authErrorMessage(l10n, authState.errorMessage);
    final theme = Theme.of(context);

    // Secure storage is genuinely unavailable (Linux keyring down, etc.):
    // the user cannot create or verify a master password, so the form is
    // not just useless, it would silently destroy state if a tap happened
    // to look successful. Replace the form with a recovery panel.
    if (authState.errorMessage == AuthErrorCodes.storageUnavailable) {
      return _StorageUnavailableScreen(
        l10n: l10n,
        theme: theme,
        isLoading: _isLoading,
        onRetry: _retryStorage,
        onExit: _exitApp,
      );
    }

    // 已启用生物识别且用户没有主动切回密码表单 => 指纹优先界面。
    final biometricFirst =
        biometricController != null && _biometricEnrolled && !_showPasswordForm;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  biometricFirst ? Icons.fingerprint : Icons.lock_outline,
                  size: 80,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.appTitle,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  biometricFirst
                      ? l10n.biometricUnlockPrompt
                      : l10n.unlockScreenSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                if (biometricFirst)
                  _buildBiometricFirst(l10n, theme)
                else
                  _buildPasswordForm(l10n, theme, errorMessage),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 指纹优先：一个主按钮 + 一个"使用主密码"的次要入口。
  Widget _buildBiometricFirst(AppLocalizations l10n, ThemeData theme) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            onPressed: _isLoading ? null : () => _unlockWithBiometric(),
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.fingerprint, size: 28),
            label: Text(l10n.biometricUnlockButton),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _isLoading
              ? null
              : () => setState(() => _showPasswordForm = true),
          child: Text(l10n.useMasterPassword),
        ),
      ],
    );
  }

  /// 主密码表单：没有启用生物识别时的默认界面，或用户主动切换后的第二选择。
  Widget _buildPasswordForm(
    AppLocalizations l10n,
    ThemeData theme,
    String? errorMessage,
  ) {
    return Column(
      children: [
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          autofocus: true,
          enabled: !_isLoading,
          onSubmitted: (_) => _unlock(),
          decoration: InputDecoration(
            labelText: l10n.masterPasswordLabel,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.key),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
            ),
            errorText: errorMessage,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: _isLoading ? null : _unlock,
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(l10n.unlock),
          ),
        ),
        // 已启用生物识别时，给一条回到指纹的路（主密码只是第二选择）。
        if (_biometricEnrolled) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _isLoading
                ? null
                : () {
                    setState(() => _showPasswordForm = false);
                    // 从密码表单切回指纹时直接拉起一次，少一步点击。
                    _unlockWithBiometric();
                  },
            icon: const Icon(Icons.fingerprint),
            label: Text(l10n.biometricUnlockButton),
          ),
        ],
      ],
    );
  }
}

/// Shown when secure storage is unreachable. Deliberately omits the unlock
/// form (it cannot succeed) and gives the user two concrete next steps:
/// retry the probe, or give up and exit. Without this, a Linux user with a
/// locked Secret Service is left with a working-looking form that silently
/// no-ops.
class _StorageUnavailableScreen extends StatelessWidget {
  const _StorageUnavailableScreen({
    required this.l10n,
    required this.theme,
    required this.isLoading,
    required this.onRetry,
    required this.onExit,
  });

  final AppLocalizations l10n;
  final ThemeData theme;
  final bool isLoading;
  final VoidCallback onRetry;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 80,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    l10n.storageUnavailableTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.storageUnavailableBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: isLoading ? null : onRetry,
                      icon: isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.refresh),
                      label: Text(l10n.retry),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: isLoading ? null : onExit,
                      icon: const Icon(Icons.power_settings_new),
                      label: Text(l10n.exit),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}