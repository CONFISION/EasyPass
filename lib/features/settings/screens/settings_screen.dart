import 'dart:io' show Directory, File, Platform;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../adapters/app_activity_guard.dart';
import '../../../app.dart';
import '../../../client/api_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/platform/app_paths.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/providers/biometric_provider.dart';
import '../../../data/services/font_discovery_service.dart';
import '../../desktop_autostart/desktop_autostart.dart';
import '../providers/font_settings_provider.dart';
import '../providers/theme_provider.dart';
import 'agent_access_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final autoLockMinutes = ref.watch(authProvider).autoLockMinutes;
    final fontState = ref.watch(fontFamilyProvider);
    final fontSetting = fontState.valueOrNull;
    final themeMode = ref.watch(themeModeProvider);
    final biometricController = ref.watch(biometricUnlockProvider);
    // MCP 端点只跑在桌面核心上；手机没有可配对的本地智能体，整组设置（含
    // 它自己的分隔线）在移动端直接不渲染，避免点进去看到不可用的页面。
    final isMobile = Platform.isAndroid || Platform.isIOS;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                _buildSectionHeader(context, l10n.securitySection),
                ListTile(
                  leading: const Icon(Icons.lock_reset),
                  title: Text(l10n.changeMasterPassword),
                  subtitle: Text(l10n.changeMasterPasswordSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _changeMasterPassword(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.timer),
                  title: Text(l10n.autoLockTimeout),
                  subtitle: Text(l10n.autoLockMinutesValue(autoLockMinutes)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _pickAutoLockTimeout(context, ref),
                ),
                if (biometricController != null)
                  const _BiometricSwitchTile(),
                const Divider(),
                _buildSectionHeader(context, l10n.dataSection),
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: Text(l10n.exportVault),
                  subtitle: Text(l10n.exportVaultSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _exportVault(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.download),
                  title: Text(l10n.importVault),
                  subtitle: Text(l10n.importVaultSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _importVault(context, ref),
                ),
                const Divider(),
                _buildSectionHeader(context, l10n.systemSection),
                _AutostartTile(coordinator: ref.watch(autostartCoordinatorProvider)),
                const Divider(),
                _buildSectionHeader(context, l10n.appearanceSection),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: Text(l10n.theme),
                  subtitle: Text(_themeSubtitle(l10n, themeMode)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _pickTheme(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.font_download_outlined),
                  title: Text(l10n.font),
                  subtitle: fontState.hasError
                      ? Text(
                          l10n.fontSettingsFailed,
                          style: TextStyle(color: theme.colorScheme.error),
                        )
                      : Text(_fontSubtitle(l10n, fontSetting)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _pickFont(context, ref),
                ),
                const Divider(),
                _buildSectionHeader(context, l10n.languageSection),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(l10n.language),
                  subtitle: Text(_languageSubtitle(context, ref)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _pickLanguage(context, ref),
                ),
                if (!isMobile) ...[
                  const Divider(),
                  _buildSectionHeader(context, l10n.agentAccessSection),
                  ListTile(
                    leading: const Icon(Icons.smart_toy_outlined),
                    title: Text(l10n.agentAccessTitle),
                    subtitle: Text(l10n.agentAccessSubtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AgentAccessScreen(),
                      ),
                    ),
                  ),
                ],
                // 「智能体活动」入口已移到侧边栏（回收站上方），且只在总开关
                // 打开时出现 —— 设置里不再重复一份。
                const Divider(),
                _buildSectionHeader(
                  context,
                  l10n.dangerZoneSection,
                  color: theme.colorScheme.error,
                ),
                ListTile(
                  leading: Icon(
                    Icons.delete_forever,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    l10n.deleteAllData,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  subtitle: Text(l10n.deleteAllDataSubtitle),
                  onTap: () => _confirmDeleteAll(context, ref),
                ),
                const Divider(),
                _buildSectionHeader(context, l10n.aboutSection),
                ListTile(
                  leading: const Icon(Icons.info),
                  title: Text(l10n.version),
                  subtitle: Text('3.1.0'),
                ),
                ListTile(
                  leading: const Icon(Icons.code),
                  title: Text(l10n.appTitle),
                  subtitle: Text(l10n.appInfo),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title, {
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: color ?? theme.colorScheme.primary,
        ),
      ),
    );
  }

  // ─── Language ──────────────────────────────────────────

  // ─── Appearance ─────────────────────────────────────────

  String _themeSubtitle(AppLocalizations l10n, ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return l10n.themeLight;
      case ThemeMode.dark:
        return l10n.themeDark;
      case ThemeMode.system:
        return l10n.followSystem;
    }
  }

  void _pickTheme(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(themeModeProvider);
    const options = [ThemeMode.system, ThemeMode.light, ThemeMode.dark];

    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.theme),
        children: options.map((mode) {
          final isSelected = mode == current;
          return ListTile(
            title: Text(_themeSubtitle(l10n, mode)),
            trailing: isSelected
                ? const Icon(Icons.check, color: Colors.green)
                : null,
            onTap: () async {
              Navigator.pop(ctx);
              await ref.read(themeModeProvider.notifier).setThemeMode(mode);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      l10n.themeApplied(_themeSubtitle(l10n, mode)),
                    ),
                  ),
                );
              }
            },
          );
        }).toList(),
      ),
    );
  }

  String _fontSubtitle(AppLocalizations l10n, String? setting) {
    if (setting == null || setting.isEmpty) return l10n.fontDefault;
    if (setting == AppConstants.systemFontOption) return l10n.fontSystem;
    if (setting == AppConstants.monospaceFontOption) return l10n.fontMonospace;
    return setting;
  }

  void _pickFont(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(fontFamilyProvider).valueOrNull;
    // 当前字体名（用于 dialog 任何状态下的"占位说明"，保证首帧一致性）：
    // loading 期间 spinner 上面有一行小字写着"当前：xxx"，data 到达后
    // _FontPickerList 自带视觉标记。
    final currentLabel = _fontSubtitle(l10n, current);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.font),
        content: SizedBox(
          width: 420,
          height: 420,
          child: Consumer(
            builder: (context, ref, _) {
              final fontsAsync = ref.watch(availableFontsProvider);
              return fontsAsync.when(
                loading: () => Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        currentLabel,
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                ),
                error: (_, _) => Center(child: Text(l10n.searchFailed)),
                data: (fonts) => _FontPickerList(
                  fonts: fonts,
                  current: current,
                  onSelect: (value) async {
                    Navigator.pop(ctx);
                    try {
                      await ref
                          .read(fontFamilyProvider.notifier)
                          .setFontFamily(value);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.fontApplied)),
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.fontSettingsFailed),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }

  String _languageSubtitle(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider);
    if (locale == null) return l10n.followSystem;
    return locale.languageCode == 'zh'
        ? l10n.languageChinese
        : l10n.languageEnglish;
  }

  void _pickLanguage(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(localeProvider);

    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.language),
        children: [
          ListTile(
            title: Text(l10n.followSystem),
            trailing: current == null
                ? const Icon(Icons.check, color: Colors.green)
                : null,
            onTap: () {
              ref.read(localeProvider.notifier).state = null;
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(l10n.languageChinese),
            trailing: current?.languageCode == 'zh'
                ? const Icon(Icons.check, color: Colors.green)
                : null,
            onTap: () {
              ref.read(localeProvider.notifier).state = const Locale('zh');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(l10n.languageEnglish),
            trailing: current?.languageCode == 'en'
                ? const Icon(Icons.check, color: Colors.green)
                : null,
            onTap: () {
              ref.read(localeProvider.notifier).state = const Locale('en');
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  // ─── Export ─────────────────────────────────────────────

  void _exportVault(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final format = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.exportDialogTitle),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'encrypted'),
            child: Row(
              children: [
                const Icon(Icons.lock),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.encryptedBackup),
                      Text(
                        l10n.encryptedBackupDesc,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'plain'),
            child: Row(
              children: [
                const Icon(Icons.description),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.plainJson),
                      Text(
                        l10n.plainJsonDesc,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'bitwarden'),
            child: Row(
              children: [
                const Icon(Icons.swap_horiz),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.bitwardenJson),
                      Text(
                        l10n.bitwardenJsonDesc,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (format == null || !context.mounted) return;

    try {
      // 文件名与对话框标题仍由 UI 决定；**内容与落盘由核心负责**。桌面把
      // FilePicker 返回的绝对路径交给 exportVault；移动端 SAF 没有可写的真实
      // 路径，先导出到私有临时文件，再由 FilePicker 通过 bytes 写入用户选择。
      // `format` 的取值与核心一致：plain / encrypted / bitwarden。
      final String baseName;
      final String dialogTitle;
      switch (format) {
        case 'plain':
          baseName = 'easypass_plain';
          dialogTitle = l10n.savePlainExportDialog;
        case 'bitwarden':
          baseName = 'easypass_bitwarden';
          dialogTitle = l10n.saveBitwardenExportDialog;
        default:
          baseName = 'easypass_backup';
          dialogTitle = l10n.saveEncryptedBackupDialog;
      }

      final now = DateTime.now();
      final date =
          '${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}';
      final filename = '${baseName}_$date.json';

      final isMobile = Platform.isAndroid || Platform.isIOS;
      if (isMobile) {
        // 移动端 FilePicker.saveFile 返回的是 SAF 的 content:// URI，核心只能
        // 写真实文件路径，所以先导出到应用私有目录，再把 bytes 交给
        // FilePicker 由它通过 SAF 写入用户选中的位置。
        final tempFile = await _createTempFile('exports', filename);
        try {
          await ref.read(vaultApiProvider).exportVault(format, tempFile.path);
          final bytes = await tempFile.readAsBytes();
          final savedPath = await AppActivityGuard.run(
            () => FilePicker.platform.saveFile(
              dialogTitle: dialogTitle,
              fileName: filename,
              bytes: bytes,
              type: FileType.custom,
              allowedExtensions: ['json'],
            ),
          );
          if (savedPath != null && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.vaultExportedTo(savedPath))),
            );
          }
        } finally {
          // 导出文件（尤其 plain JSON）只应短暂落在私有目录，导出后立刻删。
          try {
            if (await tempFile.exists()) await tempFile.delete();
          } catch (_) {
            // 清理失败不影响已经完成的导出，不在 UI 上打扰用户。
          }
        }
        return;
      }

      final path = await AppActivityGuard.run(
        () => FilePicker.platform.saveFile(
          dialogTitle: dialogTitle,
          fileName: filename,
          type: FileType.custom,
          allowedExtensions: ['json'],
        ),
      );

      if (path == null || !context.mounted) return;

      await ref.read(vaultApiProvider).exportVault(format, path);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.vaultExportedTo(path))));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.exportFailed(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ─── Import ─────────────────────────────────────────────

  void _importVault(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final isMobile = Platform.isAndroid || Platform.isIOS;

    // 先问来源 —— EasyPass 自己的备份 vs Bitwarden 迁移，两者的冲突语义不同
    // （前者沿用原 id、后者一律新建），不能靠嗅探替用户猜。
    final source = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.importSourceTitle),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'easypass'),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.importDialogTitle),
                      Text(
                        'JSON',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'bitwarden-json'),
            child: Row(
              children: [
                const Icon(Icons.swap_horiz),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.importFromBitwardenJson),
                      Text(
                        l10n.importFromBitwardenJsonDesc,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'bitwarden-csv'),
            child: Row(
              children: [
                const Icon(Icons.table_chart_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.importFromBitwardenCsv),
                      Text(
                        l10n.importFromBitwardenCsvDesc,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (source == null || !context.mounted) return;

    final isBitwarden = source.startsWith('bitwarden-');
    final extension = source == 'bitwarden-csv' ? 'csv' : 'json';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.importDialogTitle),
        content: Text(l10n.importDialogMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.import),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    File? tempImportFile;
    try {
      // 移动端 SAF 的 path 不是可读的真实路径，必须让 FilePicker 把 bytes
      // 读进内存，再落到核心能访问的临时文件；桌面沿用原来的 path 分支。
      final FilePickerResult? result;
      if (isMobile) {
        result = await AppActivityGuard.run(
          () => FilePicker.platform.pickFiles(
            dialogTitle: l10n.pickImportFileTitle,
            type: FileType.custom,
            allowedExtensions: [extension],
            withData: true,
          ),
        );
      } else {
        result = await AppActivityGuard.run(
          () => FilePicker.platform.pickFiles(
            dialogTitle: l10n.pickImportFileTitle,
            type: FileType.custom,
            allowedExtensions: [extension],
          ),
        );
      }

      if (result == null || result.files.isEmpty || !context.mounted) return;

      final picked = result.files.single;
      String path;
      if (isMobile) {
        final bytes = picked.bytes;
        if (bytes == null) return;
        tempImportFile = await _createTempFile('imports', picked.name);
        await tempImportFile.writeAsBytes(bytes, flush: true);
        path = tempImportFile.path;
      } else {
        final pickedPath = picked.path;
        if (pickedPath == null || pickedPath.isEmpty) return;
        path = pickedPath;
      }

      // 走哪条导入路径在**读文件之前**就定了：Bitwarden 的 JSON 若是加密导出，
      // 交给导入器报"请改用未加密导出"，比在这里硬猜更准确。
      // 文件读取、解析、写库全部在核心里；UI 只传绝对路径 + 格式。
      final report = await ref
          .read(vaultApiProvider)
          .importVault(isBitwarden ? _bitwardenFormat(source) : 'easypass', path);

      if (!context.mounted) return;

      final entries = _asCount(report['imported'] ?? report['entries']);
      final folders = _asCount(report['folders']);
      final skipped = _asCount(report['skipped']);
      final cardsAsNotes = _asCount(report['cardsAsNotes']);
      final extraUris = _asCount(report['extraUris']);

      final buffer = StringBuffer(
        isBitwarden
            ? l10n.importedSummary(entries, folders)
            : l10n.importedCounts(entries, folders),
      );
      if (cardsAsNotes > 0 || extraUris > 0) {
        buffer.write(
          '\n${l10n.importedLossyNotes(cardsAsNotes, extraUris)}',
        );
      }
      if (skipped > 0) {
        buffer.write('\n${l10n.importedSkipped(skipped)}');
        // 核心（M4 起）除了计数还回 `skippedDetails` 明细，有就一并展示 ——
        // 用户需要读到"为什么这条被跳过"。
        final details = report['skippedDetails'];
        if (details is List && details.isNotEmpty) {
          buffer.write(
            '\n${l10n.importedSkippedDetails(details.join('; '))}',
          );
        }
      }
      _showImportResult(context, buffer.toString());
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.importFailed(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (tempImportFile != null) {
        try {
          await tempImportFile.delete();
        } catch (_) {
          // 临时文件可能已被系统清理，删除失败不影响导入结果。
        }
      }
    }
  }

  /// 在应用数据目录下建一个临时文件（移动端 SAF 不提供核心可写的真实路径）。
  static Future<File> _createTempFile(String subdir, String filename) async {
    final dir = Directory(p.join(AppPaths.dataDirectory.path, subdir));
    await dir.create(recursive: true);
    return File(
      p.join(
        dir.path,
        '${DateTime.now().microsecondsSinceEpoch}_${p.basename(filename)}',
      ),
    );
  }

  /// 导入来源 → `VaultApi.importVault` 的 `format`。
  static String _bitwardenFormat(String source) =>
      source == 'bitwarden-csv' ? 'bitwardenCsv' : 'bitwardenJson';

  /// 核心回的计数一律按 num 容错（缺失 / 类型不对都退化成 0，不抛异常）。
  static int _asCount(Object? value) {
    if (value is num) return value.toInt();
    if (value is List) return value.length;
    return 0;
  }

  /// 导入结果提示。跳过的条目用更长的展示时间 —— 用户需要读到原因。
  void _showImportResult(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: message.length > 120 ? 12 : 4),
      ),
    );
  }

  // ─── Change Master Password ─────────────────────────────

  void _changeMasterPassword(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.changeMasterPassword),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentController,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.currentMasterPasswordLabel,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.key),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.newMasterPasswordLabel,
                  hintText: l10n.masterPasswordHint,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.lock_reset),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                obscureText: true,
                onSubmitted: (_) => Navigator.pop(ctx, true),
                decoration: InputDecoration(
                  labelText: l10n.confirmNewPasswordLabel,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.lock_reset),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              final success = await ref
                  .read(authProvider.notifier)
                  .changeMasterPassword(
                    currentController.text,
                    newController.text,
                    confirmController.text,
                  );
              final error = ref.read(authProvider).errorMessage;
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (context.mounted) {
                final messenger = ScaffoldMessenger.of(context);
                final appL10n = AppLocalizations.of(context);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? appL10n.masterPasswordChanged
                          : appL10n.failedWithError(
                              authErrorMessage(appL10n, error),
                            ),
                    ),
                    backgroundColor: success ? null : Colors.red,
                  ),
                );
              }
            },
            child: Text(l10n.change),
          ),
        ],
      ),
    );
  }

  // ─── Auto-lock Timeout ──────────────────────────────────

  void _pickAutoLockTimeout(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(authProvider).autoLockMinutes;
    // 与 AuthNotifier.setAutoLockMinutes 的 clamp(1, 60) 对齐：
    // 每一个可存下来的值都要能在 UI 里选到，60 分钟也要能选（旧列表止于 30）。
    const options = [1, 3, 5, 15, 30, 60];

    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.autoLockTimeout),
        children: options.map((minutes) {
          final isSelected = minutes == current;
          return ListTile(
            title: Text(l10n.autoLockMinutesValue(minutes)),
            trailing: isSelected
                ? const Icon(Icons.check, color: Colors.green)
                : null,
            onTap: () async {
              Navigator.pop(ctx);
              try {
                await ref
                    .read(authProvider.notifier)
                    .setAutoLockMinutes(minutes);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        l10n.autoLockSet(l10n.autoLockMinutesValue(minutes)),
                      ),
                    ),
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(l10n.errorFailedToSaveSettings),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
          );
        }).toList(),
      ),
    );
  }

  // ─── Delete All ─────────────────────────────────────────

  void _confirmDeleteAll(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAllDataTitle),
        content: Text(l10n.deleteAllDataMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              // 清库由核心在**一个事务**里完成（`deleteAllData`）；UI 不再自己
              // 遍历 getAllEntries / deleteEntry / deleteFolder —— 那条旁路既
              // 绕过了文件夹解绑语义，半途失败还会留下"删了一半"的库。
              try {
                await ref.read(vaultApiProvider).deleteAllData();
              } catch (e) {
                // 静默失败会看起来像"按钮坏了"，必须显式报错。
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(l10n.failedWithError(e.toString())),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
                return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.allDataDeleted)));
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.deleteAll),
          ),
        ],
      ),
    );
  }
}

// ─── Font Picker List ────────────────────────────────────

class _FontPickerList extends StatefulWidget {
  final FontList fonts;
  final String? current;
  final ValueChanged<String?> onSelect;

  const _FontPickerList({
    required this.fonts,
    required this.current,
    required this.onSelect,
  });

  @override
  State<_FontPickerList> createState() => _FontPickerListState();
}

class _AutostartTile extends ConsumerStatefulWidget {
  const _AutostartTile({required this.coordinator});
  final AutostartCoordinator coordinator;

  @override
  ConsumerState<_AutostartTile> createState() => _AutostartTileState();
}

class _AutostartTileState extends ConsumerState<_AutostartTile> {
  AutostartStatus? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final status = await widget.coordinator.query();
    if (!mounted) return;
    setState(() => _status = status);
  }

  Future<void> _setEnabled(bool value) async {
    setState(() => _busy = true);
    try {
      if (value) {
        await widget.coordinator.enable();
      } else {
        await widget.coordinator.disable();
      }
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value ? l10n.autostartEnabled : l10n.autostartDisabled,
          ),
        ),
      );
    } on AutostartException catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.autostartFailed(e.message)),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.autostartFailed(e.toString())),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = _status;
    final supported = status?.platform == AutostartSupport.supported;
    return ListTile(
      leading: const Icon(Icons.power_settings_new),
      title: Text(l10n.autostartTitle),
      subtitle: Text(
        !supported
            ? l10n.autostartUnsupported
            : status?.enabled == true
                ? l10n.autostartSubtitleEnabled
                : l10n.autostartSubtitleDisabled,
      ),
      trailing: supported
          ? Switch(
              value: status?.enabled ?? false,
              onChanged: _busy ? null : _setEnabled,
            )
          : null,
    );
  }
}

class _FontPickerListState extends State<_FontPickerList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = _query.trim().toLowerCase();

    final bundled = q.isEmpty
        ? widget.fonts.bundled
        : widget.fonts.bundled
              .where((f) => f.toLowerCase().contains(q))
              .toList();
    final system = q.isEmpty
        ? widget.fonts.system
        : widget.fonts.system
              .where((f) => f.toLowerCase().contains(q))
              .toList();

    final hasResults = bundled.isNotEmpty || system.isNotEmpty;

    Widget tile(String title, String? value) {
      final selected = widget.current == value;
      return ListTile(
        dense: true,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: selected
            ? const Icon(Icons.check, color: Colors.green)
            : null,
        onTap: () => widget.onSelect(value),
      );
    }

    Widget groupHeader(String title) {
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          title,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
      );
    }

    return Column(
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: l10n.fontSearchHint,
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: hasResults
              ? ListView(
                  children: [
                    if (q.isEmpty) ...[
                      tile(l10n.fontDefault, null),
                      tile(l10n.fontSystem, AppConstants.systemFontOption),
                      tile(
                        l10n.fontMonospace,
                        AppConstants.monospaceFontOption,
                      ),
                    ],
                    if (bundled.isNotEmpty) ...[
                      groupHeader(l10n.fontAssetSection),
                      ...bundled.map((f) => tile(f, f)),
                    ],
                    if (system.isNotEmpty) ...[
                      groupHeader(l10n.fontSystemSection),
                      ...system.map((f) => tile(f, f)),
                    ],
                  ],
                )
              : Center(child: Text(l10n.fontNoResults)),
        ),
      ],
    );
  }
}

/// 设置页的生物识别开关。只在移动端（[biometricUnlockProvider] 非 null）渲染；
/// 做成局部的 ConsumerStatefulWidget，避免把整页 SettingsScreen 改成有状态后
/// 改变既有测试与页面生命周期。
class _BiometricSwitchTile extends ConsumerStatefulWidget {
  const _BiometricSwitchTile();

  @override
  ConsumerState<_BiometricSwitchTile> createState() =>
      _BiometricSwitchTileState();
}

class _BiometricSwitchTileState extends ConsumerState<_BiometricSwitchTile> {
  bool _loading = true;
  bool _available = false;
  bool _enrolled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final controller = ref.read(biometricUnlockProvider);
    if (controller == null) {
      _loading = false;
      return;
    }

    try {
      final available = await controller.isAvailable;
      final enrolled = available ? await controller.isEnrolled : false;
      if (!mounted) return;
      setState(() {
        _available = available;
        _enrolled = enrolled;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _available = false;
        _enrolled = false;
        _loading = false;
      });
    }
  }

  Future<void> _toggle(bool value) async {
    final controller = ref.read(biometricUnlockProvider);
    if (controller == null || _busy) return;

    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      if (value) {
        final enabled = await controller.enable();
        if (!mounted) return;
        setState(() {
          _busy = false;
          if (enabled) _enrolled = true;
        });
        if (!enabled) {
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.biometricEnableFailed)),
          );
        }
      } else {
        await controller.disable();
        if (!mounted) return;
        setState(() {
          _busy = false;
          _enrolled = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.biometricEnableFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final available = _available && !_loading;
    final subtitle = _loading
        ? l10n.biometricUnlockSubtitle
        : (available ? l10n.biometricUnlockSubtitle : l10n.biometricUnavailable);

    return SwitchListTile(
      secondary: const Icon(Icons.fingerprint),
      title: Text(l10n.biometricUnlockTitle),
      subtitle: Text(subtitle),
      value: _enrolled,
      onChanged: available && !_busy ? _toggle : null,
    );
  }
}

