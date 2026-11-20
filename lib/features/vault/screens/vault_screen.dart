import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../adapters/secure_clipboard.dart';
import '../../../client/api_providers.dart';
import '../../../data/models/entry_type.dart';
import '../../../data/models/vault_item.dart';
import '../../../l10n/app_localizations.dart';
import '../../../protocol/codecs.dart' show WireFolder;
import '../../auth/providers/auth_provider.dart';
import '../../settings/providers/agent_access_provider.dart';
import '../../settings/screens/agent_access_screen.dart';
import '../providers/vault_provider.dart';
import '../widgets/entry_card.dart';
import '../widgets/entry_type_bits.dart';
import 'vault_screen_compact.dart';

/// 文件夹可选图标（持久化在 `folders.icon` 的稳定名字上）。
///
/// 只放一小撮固定图标：够区分常见用途，又不至于让选择器变成图标大卖场。
/// 名字进了数据库就是契约，**只增不改**；未知名字回退到 [Icons.folder]。
const Map<String, IconData> _folderIcons = {
  'folder': Icons.folder,
  'work': Icons.work_outline,
  'home': Icons.home_outlined,
  'star': Icons.star_outline,
  'lock': Icons.lock_outline,
  'key': Icons.vpn_key_outlined,
  'card': Icons.credit_card,
  'bookmark': Icons.bookmark_border,
};

/// `folders.icon` → Material 图标（含旧数据 / 未知名字的回退）。
IconData _folderIconData(String? name) => _folderIcons[name] ?? Icons.folder;

class VaultScreen extends ConsumerWidget {
  const VaultScreen({super.key});

  /// Fixed sidebar width in logical pixels.
  ///
  /// Deliberately a fixed width instead of the old `flex: 2 / maxWidth: 300`
  /// ratio: in a narrow window the ratio squeezed the sidebar to ~130px, which
  /// pushed the brand header past its Row and produced the overflow stripes the
  /// user saw. A fixed 248px keeps the header and the folder list readable, and
  /// at the 900px minimum window width (enforced natively in
  /// `windows/runner/win32_window.cpp`) it still leaves ~650px for the entries.
  static const double _sidebarWidth = 248;

  /// Height of the top strip of **both** columns: the sidebar's brand header and
  /// the right column's toolbar.
  ///
  /// Shared on purpose. Each side centres its own content inside a fixed-height
  /// box of this value, so the divider under the brand header and the divider
  /// under the toolbar land on the exact same y coordinate by construction —
  /// not because padding and font metrics happen to add up. Change this one
  /// value and both columns follow.
  static const double _topBarHeight = 64;

  /// Height of the type-filter strip under the toolbar. Its own constant (not
  /// [_topBarHeight]): it sits *below* the shared top bar, so it must not take
  /// part in the "both dividers share one height" coupling.
  static const double _typeFilterHeight = 48;

  /// 窄屏（手机）与桌面布局的分界宽度（逻辑像素）。
  ///
  /// 720 落在手机横屏（约 640–700dp）之上、Windows 原生最小窗口 900px 之下：
  /// 手机 / 小平板走底部导航，桌面端保持原来的两栏布局，互不打扰。
  static const double _compactBreakpoint = 720;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 用 LayoutBuilder 而不是 MediaQuery：宽度约束就是本页真正拿到的宽度，
    // 嵌在别的容器里（测试 / 分栏）也不会误判。
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _compactBreakpoint) {
          return const VaultScreenCompact();
        }
        return _buildDesktop(context, ref);
      },
    );
  }

  /// ≥720dp 的桌面布局：与手机适配前完全一致（侧边栏 + 工具栏 + 类型筛选）。
  Widget _buildDesktop(BuildContext context, WidgetRef ref) {
    final showFavorites = ref.watch(showFavoritesProvider);
    final folderName = ref.watch(selectedFolderNameProvider);
    final selectedType = ref.watch(selectedEntryTypeProvider);
    // 一条流搞定 文件夹 + 类型 + 收藏 的叠加过滤（见 vault_provider.dart）。
    final entriesAsync = ref.watch(filteredVaultEntriesProvider);
    final l10n = AppLocalizations.of(context);

    // Context title of the right pane. The brand is NOT part of it: "EasyPass"
    // is shown once, at the top of the sidebar (see _buildSidebar).
    String title;
    if (showFavorites) {
      title = l10n.favoritesTitle;
    } else if (folderName != null) {
      title = folderName;
    } else {
      title = l10n.allItems;
    }

    return Scaffold(
      // Two full-height columns and no top-level AppBar: the sidebar owns the
      // brand and stretches from the very top to the very bottom of the window,
      // while the right column carries its own toolbar (context title + the five
      // global actions).
      body: Stack(
        children: [
          SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                    width: _sidebarWidth, child: _buildSidebar(context, ref)),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildToolbar(context, ref, l10n, title),
                      const Divider(height: 1, key: ValueKey('toolbarDivider')),
                      _buildTypeFilterBar(context, ref, l10n),
                      const Divider(height: 1, key: ValueKey('typeFilterDivider')),
                      Expanded(
                        child: _buildEntriesArea(
                          context,
                          ref,
                          entriesAsync,
                          selectedType,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // FAB 放在 body 里而不是 `Scaffold.floatingActionButton`：
          // Flutter 的 floating SnackBar 会坐在 **FAB 顶部**（scaffold.dart
          // 的 `snackBarYOffsetBase = floatingActionButtonRect.top`），
          // 结果底部提示气泡被抬高 ~80px，用户看到的"不贴底"就是它。
          // 放到 body 的 Stack 里视觉位置不变，但 Scaffold 不再给它让位，
          // 气泡就能贴到底边（宽 380 居中，与右下角 FAB 不重叠）。
          //
          // Icon-only on purpose (the user asked for a minimal UI): the tooltip
          // stays so the button keeps an accessible name on hover / for screen
          // readers without taking up visual space.
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              onPressed: () => context.push('/vault/add'),
              tooltip: l10n.add,
              child: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }

  /// Right-column toolbar: the context title (all items / favorites / folder
  /// name) followed by the five global actions.
  ///
  /// It carries no brand on purpose — "EasyPass" appears exactly once, at the top
  /// of the sidebar. Keeping the context title means "which folder am I looking
  /// at" stays visible after the AppBar is gone; if it ever feels redundant, drop
  /// the [Expanded] Text and the toolbar becomes a pure action row.
  Widget _buildToolbar(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String title,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SizedBox(
        // Same height as the sidebar's brand header (_topBarHeight): both columns
        // centre their content in a fixed-height box of that value, which is what
        // makes the two dividers below them line up exactly.
        height: _topBarHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    title,
                    style: theme.textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () {
                  showSearch(
                    context: context,
                    delegate: VaultSearchDelegate(
                      // SearchDelegate 的 searchFieldLabel 是无 context 的
                      // getter，拿不到 AppLocalizations，所以文案从外面传。
                      searchHint: l10n.searchHint,
                      // 搜索结果是独立 route：编辑 / 删除在关闭搜索后交给
                      // 保险库页处理（菜单本身还是弹在搜索页上）。
                      onEditEntry: (item) async =>
                          context.push('/vault/edit/${item.id}'),
                      onDeleteEntry: (item) =>
                          _confirmDeleteEntry(context, ref, item),
                    ),
                  );
                },
                tooltip: l10n.searchTooltip,
              ),
              IconButton(
                icon: const Icon(Icons.auto_fix_high),
                onPressed: () => context.push('/generator'),
                tooltip: l10n.generatorTooltip,
              ),
              IconButton(
                icon: const Icon(Icons.health_and_safety_outlined),
                onPressed: () => context.push('/health'),
                tooltip: l10n.healthReport,
              ),
              IconButton(
                icon: const Icon(Icons.lock_outline),
                onPressed: () {
                  ref.read(authProvider.notifier).lock();
                },
                tooltip: l10n.lockTooltip,
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push('/settings'),
                tooltip: l10n.settings,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Type filter: All / Login / Secure note / Identity / SSH key.
  ///
  /// Deliberately a chips row *under* the toolbar instead of a second toolbar:
  /// it composes with both the folder selection and the favourites view (the
  /// combination happens in [filteredVaultEntriesProvider]), and the chip row
  /// scrolls horizontally so the 900px minimum window never overflows.
  Widget _buildTypeFilterBar(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final selected = ref.watch(selectedEntryTypeProvider);

    return Material(
      color: theme.colorScheme.surface,
      child: SizedBox(
        key: const ValueKey('typeFilterBar'),
        height: _typeFilterHeight,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Tooltip(
                message: l10n.entryTypeFilterTooltip,
                child: Icon(
                  Icons.filter_alt_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    // null 打头 = "全部类型"（不筛选）。
                    for (final type in <EntryType?>[null, ...EntryType.values])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey('typeChip-${type?.wireName ?? 'all'}'),
                          label: Text(
                            type == null
                                ? l10n.entryTypeAll
                                : EntryTypeBits.label(l10n, type),
                          ),
                          labelStyle: theme.textTheme.labelMedium,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          selected: selected == type,
                          onSelected: (_) {
                            ref
                                .read(selectedEntryTypeProvider.notifier)
                                .state = type;
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntriesArea(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<VaultItem>> entriesAsync,
    EntryType? selectedType,
  ) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return entriesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline,
                size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(l10n.failedToLoadVault(error.toString())),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                // 列表走的是 filteredVaultEntriesProvider，出错时三个都要重取。
                ref.invalidate(vaultEntriesProvider);
                ref.invalidate(vaultFavoritesProvider);
                ref.invalidate(filteredVaultEntriesProvider);
              },
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return _buildEmptyState(context, l10n, selectedType);
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 80),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return EntryCard(
                  item: item,
                  onTap: () => context.push('/vault/entry/${item.id}'),
                  // 右键 / ⋮ = 在鼠标位置弹出编辑 / 删除浮窗，不用先进详情页。
                  onSecondaryTap: (position) =>
                      _showEntryActions(context, ref, item, position),
                  onMore: (position) =>
                      _showEntryActions(context, ref, item, position),
                  // 只有登录条目给"复制密码"。
                  onCopyPassword: item.isAutofillable
                      ? () => _copyPassword(context, item)
                      : null,
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Empty state: with a type filter active it says *which* type is empty
  /// (`entryTypeEmptyForType`), otherwise it keeps the original vault copy.
  Widget _buildEmptyState(
    BuildContext context,
    AppLocalizations l10n,
    EntryType? selectedType,
  ) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    final title = selectedType == null
        ? l10n.emptyVaultTitle
        : l10n.entryTypeEmptyForType(EntryTypeBits.label(l10n, selectedType));
    final hint = selectedType == null ? l10n.emptyVaultHint : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selectedType == null
                  ? Icons.lock_open
                  : EntryTypeBits.icon(selectedType),
              size: 80,
              color: muted.withAlpha(100),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(color: muted),
              textAlign: TextAlign.center,
            ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(
                hint,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Copies a login entry's password.
  ///
  /// The plaintext comes from the already-decrypted [VaultItem] (decryption is
  /// the repository mapper's job); it goes straight to the clipboard and is
  /// never logged, printed or stored.
  Future<void> _copyPassword(BuildContext context, VaultItem item) async {
    final password = item.loginOrEmpty.password;
    if (password.isEmpty) return;
    await SecureClipboard.copySecret(password);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).passwordCopied)),
    );
  }

  // ─── Persistent Sidebar ─────────────────────────────────

  Widget _buildSidebar(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final foldersAsync = ref.watch(foldersProvider);
    // 「智能体活动」入口**只在智能体访问总开关打开时出现**（默认隐藏）。
    final agentEnabled =
        ref.watch(agentAccessEnabledProvider).valueOrNull ?? false;

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header — the single place the brand is shown. Fixed height shared
            // with the right toolbar (_topBarHeight), content centred inside it,
            // so the divider below sits at the same y as the toolbar's.
            SizedBox(
              height: _topBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.security,
                        size: 32, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    // Expanded is what makes `ellipsis` actually take effect: the
                    // bare Text asked for its intrinsic width, so the Row overflowed
                    // as soon as the sidebar got narrow (the yellow/black stripes).
                    Expanded(
                      child: Text(
                        l10n.appTitle,
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, key: ValueKey('sidebarHeaderDivider')),
            ListTile(
              leading: const Icon(Icons.inventory_2),
              title: Text(
                l10n.allItems,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: ref.watch(selectedFolderIdProvider) == null &&
                  !ref.watch(showFavoritesProvider),
              onTap: () {
                ref.read(selectedFolderIdProvider.notifier).state = null;
                ref.read(showFavoritesProvider.notifier).state = false;
              },
            ),
            ListTile(
              leading: const Icon(Icons.star),
              title: Text(
                l10n.favorites,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: ref.watch(showFavoritesProvider),
              onTap: () {
                ref.read(showFavoritesProvider.notifier).state = true;
                ref.read(selectedFolderIdProvider.notifier).state = null;
              },
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.foldersSection,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, size: 20),
                    onPressed: () => _showFolderDialog(context, ref),
                    tooltip: l10n.newFolder,
                  ),
                ],
              ),
            ),
            foldersAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
              data: (folders) => Expanded(
                child: ListView.builder(
                  itemCount: folders.length,
                  itemBuilder: (context, index) {
                    final folder = folders[index];
                    // 桌面端必须有**看得见**的入口：长按是触屏手势，鼠标用户
                    // 不会去长按，右键也没有绑定 —— 用户反馈的"文件夹只能加
                    // 不能删"就是这么来的。这里给 ⋮ 按钮 + 右键两条明路，
                    // 长按继续保留（触屏/习惯用户）。
                    return GestureDetector(
                      onSecondaryTap: () =>
                          _showFolderActions(context, ref, folder),
                      child: ListTile(
                        // 图标来自 folders.icon（2.3.0 起真正接上），缺省是文件夹。
                        leading: Icon(_folderIconData(folder.icon)),
                        // Folder names are user input and can be arbitrarily long.
                        title: Text(
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.more_vert, size: 18),
                          visualDensity: VisualDensity.compact,
                          tooltip: l10n.folderActions,
                          onPressed: () =>
                              _showFolderActions(context, ref, folder),
                        ),
                        selected: ref.watch(selectedFolderIdProvider) == folder.id &&
                            !ref.watch(showFavoritesProvider),
                        onTap: () {
                          ref.read(selectedFolderIdProvider.notifier).state = folder.id;
                          ref.read(showFavoritesProvider.notifier).state = false;
                        },
                        // 长按 = 重命名 / 删除（桌面端没有右键菜单的等价入口）。
                        onLongPress: () =>
                            _showFolderActions(context, ref, folder),
                      ),
                    );
                  },
                ),
              ),
            ),
            // The generator and settings entries live in the right-column
            // toolbar; they are intentionally not duplicated down here. The
            // bottom strip is reserved for *views of the vault*: 智能体活动
            // （仅在总开关打开时）与回收站 —— 桌面端必须有看得见的入口。
            const Divider(height: 1),
            if (agentEnabled)
              ListTile(
                // 用 smart_toy 而不是 Icons.history：与本应用其它"智能体"
                // 图标一致；history 字形在这个构建里没渲染出来（用户实测）。
                leading: Icon(
                  Icons.smart_toy_outlined,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  l10n.agentAuditTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => context.push('/vault/agent-audit'),
              ),
            // 免询问读取的**全局入口指示**（H4）：只要存在 standing read 就常驻，
            // 点进去可以逐配对撤销。不存在的用户完全看不到这一行。
            if (agentEnabled) const _AgentStandingReadIndicator(),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                l10n.trashTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => context.push('/vault/trash'),
            ),
          ],
        ),
      ),
    );
  }

  /// 新建 / 编辑文件夹对话框（共用一套：名字 + 图标选择器）。
  ///
  /// [folder] 为 null = 新建；否则是重命名 / 改图标，走
  /// [VaultApi.updateFolder]（id 由核心维护，UI 不再自己造 id / 时间戳）。
  void _showFolderDialog(
    BuildContext context,
    WidgetRef ref, {
    WireFolder? folder,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isEdit = folder != null;
    final nameController = TextEditingController(text: folder?.name ?? '');
    var selectedIcon = folder?.icon ?? _folderIcons.keys.first;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? l10n.folderEditTitle : l10n.newFolder),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.folderNameLabel,
                    hintText: l10n.folderNameHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.folderIconLabel,
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final icon in _folderIcons.entries)
                      _buildFolderIconChoice(
                        theme: theme,
                        iconName: icon.key,
                        icon: icon.value,
                        selected: icon.key == selectedIcon,
                        onSelected: () =>
                            setDialogState(() => selectedIcon = icon.key),
                      ),
                  ],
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
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                // 文件夹 id / 时间戳由核心生成，UI 只给名字与图标。
                final api = ref.read(vaultApiProvider);
                try {
                  if (isEdit) {
                    await api.updateFolder(
                      folder.id,
                      name: name,
                      icon: selectedIcon,
                    );
                  } else {
                    await api.addFolder(name, icon: selectedIcon);
                  }
                } catch (error) {
                  // 写不进去就明说，对话框留着让用户重试 —— 否则界面看起来像
                  // "点了没反应"（核心没起、恰好锁上等都会走到这里）。
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.failedWithError('$error'))),
                    );
                  }
                  return;
                }
                // 不需要 invalidate：核心写完会推 `folders` 主题，
                // foldersProvider 自己重取（2.3.1 起）。
                if (ctx.mounted) Navigator.pop(ctx);
                if (isEdit && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.folderRenamed)),
                  );
                }
              },
              child: Text(isEdit ? l10n.saveChanges : l10n.create),
            ),
          ],
        ),
      ),
    );
  }

  /// 图标选择器里的一格：选中态用 filledTonal，一眼能看出当前选择。
  Widget _buildFolderIconChoice({
    required ThemeData theme,
    required String iconName,
    required IconData icon,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    final key = ValueKey('folderIcon-$iconName');
    if (selected) {
      return IconButton.filledTonal(
        key: key,
        icon: Icon(icon),
        onPressed: onSelected,
        tooltip: iconName,
      );
    }
    return IconButton(
      key: key,
      icon: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
      onPressed: onSelected,
      tooltip: iconName,
    );
  }

  /// 条目的右键 / ⋮ 菜单：编辑 / 删除，**在鼠标位置弹浮窗**（不是底部弹窗）。
  ///
  /// 浮窗本体在顶层 [_showEntryContextMenu]：搜索页（独立 route）也用同一份。
  Future<void> _showEntryActions(
    BuildContext context,
    WidgetRef ref,
    VaultItem item,
    Offset globalPosition,
  ) async {
    final action = await _showEntryContextMenu(context, globalPosition);
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'edit':
        context.push('/vault/edit/${item.id}');
      case 'delete':
        await _confirmDeleteEntry(context, ref, item);
    }
  }

  /// 列表内删除：移入回收站，并给一次「撤销」机会（与详情页/编辑页语义一致）。
  Future<void> _confirmDeleteEntry(
    BuildContext context,
    WidgetRef ref,
    VaultItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(vaultApiProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: Text(l10n.deleteEntryTitle),
          content: Text(l10n.deleteEntryMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: scheme.error),
              child: Text(l10n.trashMoveAction),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    try {
      // 软删（进回收站）；失败会抛异常，统一走下面的 catch。
      await api.deleteItem(item.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.trashMoved),
          // 带 action 的 SnackBar 默认 persist=true（永不消失），显式关掉。
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () async {
              try {
                await api.restoreItem(item.id);
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.trashRestored(item.name))),
                );
              } catch (_) {
                // 恢复失败（例如已在回收站里被彻底删除）不打扰。
              }
            },
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.failedWithError('$error'))),
      );
    }
  }

  /// 文件夹的长按菜单：重命名 / 删除。
  ///
  /// 用 bottom sheet 而不是对话框：桌面窄窗下它天然不会溢出，条目也是
  /// 定宽列表项。
  void _showFolderActions(BuildContext context, WidgetRef ref, WireFolder folder) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                children: [
                  Icon(_folderIconData(folder.icon), size: 20),
                  const SizedBox(width: 8),
                  // 文件夹名是用户输入，必须 Expanded 才能走 ellipsis。
                  Expanded(
                    child: Text(
                      folder.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: Text(l10n.renameFolder),
              onTap: () {
                Navigator.pop(sheetContext);
                _showFolderDialog(context, ref, folder: folder);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: theme.colorScheme.error),
              title: Text(
                l10n.delete,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _confirmDeleteFolder(context, ref, folder);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// 删除文件夹前的检查与确认。
  ///
  /// **不暴力删除**：先把里面的条目数查出来。空文件夹给普通确认；有条目的
  /// 必须明确告诉用户"有多少条、条目不会被删、会被移到『无文件夹』"，
  /// 确认按钮也换成带"保留条目"字样的措辞，避免误点。
  /// 真正的删除走核心的 `removeFolder`（先把条目的 folder_id 清空，再删文件夹），
  /// 任何情况下都不会删除条目本身。
  Future<void> _confirmDeleteFolder(
      BuildContext context, WidgetRef ref, WireFolder folder) async {
    final l10n = AppLocalizations.of(context);

    final int entryCount;
    try {
      entryCount = await ref.read(vaultApiProvider).countItemsInFolder(folder.id);
    } catch (error) {
      // 连数都数不出来时不要装作成功：直接告诉用户失败原因。
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.failedWithError('$error'))),
        );
      }
      return;
    }
    if (!context.mounted) return;

    final hasEntries = entryCount > 0;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteFolderTitle),
        content: Text(hasEntries
            ? l10n.deleteFolderNotEmptyMessage(folder.name, entryCount)
            : l10n.deleteFolderMessage(folder.name)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () async {
              try {
                // removeFolder 会先把条目的 folder_id 清空（否则留下幽灵条目）。
                await ref.read(vaultApiProvider).removeFolder(folder.id);
                // 选中态是本页的 UI 状态，必须显式清掉：文件夹已经从库里消失，
                // 继续"选中"它会让标题挂着不存在的名字。列表本身由核心推
                // `folders` 主题，不需要（也不能）手动 invalidate。
                if (ref.read(selectedFolderIdProvider) == folder.id) {
                  ref.read(selectedFolderIdProvider.notifier).state = null;
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.folderDeleted(folder.name))),
                  );
                }
              } catch (error) {
                // 删不掉就明说（对话框留着，用户可以重试或取消），
                // 否则界面看起来就是"点了没反应"。
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.failedWithError('$error'))),
                  );
                }
              }
            },
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            child: Text(hasEntries ? l10n.deleteFolderKeepEntries : l10n.delete),
          ),
        ],
      ),
    );
  }
}

// ─── Search Delegate ─────────────────────────────────────

/// 保险库搜索页（桌面工具栏与手机 AppBar 共用）。
///
/// 公开而不是私有：窄屏布局 [VaultScreenCompact] 也必须走同一份搜索实现，
/// 否则桌面 / 手机两套搜索的文案、前缀提示、结果卡片会各长一个样。
class VaultSearchDelegate extends SearchDelegate<String?> {
  /// Hint of the search field (`l10n.searchHint`), forwarded to the base
  /// constructor: [SearchDelegate.searchFieldLabel] is a context-free field and
  /// cannot reach `AppLocalizations` on its own.
  ///
  /// [onEditEntry] / [onDeleteEntry] 由保险库页提供：搜索路由先关闭自己，
  /// 再让页面处理（页面上下文在搜索关闭后依然有效）。
  VaultSearchDelegate({
    required String searchHint,
    this.onEditEntry,
    this.onDeleteEntry,
  }) : super(searchFieldLabel: searchHint);

  final Future<void> Function(VaultItem item)? onEditEntry;
  final Future<void> Function(VaultItem item)? onDeleteEntry;

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => close(context, null));
  }

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults(context);

  Widget _buildSearchResults(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // 空查询不给"没有结果"，而是把前缀用法摆出来（searchPrefixesHint）。
    if (query.trim().isEmpty) {
      return _buildPrefixesHint(context, l10n);
    }

    // 搜索走仓储的 searchItems：type: / folder: / url: 前缀 + 身份 / SSH /
    // 自定义字段匹配，结果与列表用同一张卡片渲染。
    //
    // 用 [Consumer] 而不是外面传进来的 WidgetRef：搜索页是独立的 route，
    // 它的 build 不会被保险库页的重建带动 —— 如果在这里 `ref.watch` 保险库页的
    // ref，异步结果回来时没人重建，界面会一直卡在转圈上（每个新按键才顺带刷新
    // 上一次的结果）。Consumer 自己订阅自己重建，才是对的。
    return Consumer(
      builder: (context, ref, _) {
        final results = ref.watch(searchResultsProvider(query));

        return results.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(child: Text(l10n.searchFailed)),
          data: (items) {
            if (items.isEmpty) {
              return Center(child: Text(l10n.noResultsFound));
            }
            return ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 80),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                // 搜索结果的右键 / ⋮：与主列表同一个浮窗菜单。
                void openMenu(Offset position) =>
                    _showEntryActionsFor(context, item, position);
                return EntryCard(
                  item: item,
                  onTap: () {
                    close(context, null);
                    context.push('/vault/entry/${item.id}');
                  },
                  onSecondaryTap: openMenu,
                  onMore: openMenu,
                );
              },
            );
          },
        );
      },
    );
  }

  /// 搜索结果的右键 / ⋮ 菜单：先关搜索路由，再交给保险库页执行。
  Future<void> _showEntryActionsFor(
    BuildContext context,
    VaultItem item,
    Offset globalPosition,
  ) async {
    final action = await _showEntryContextMenu(context, globalPosition);
    if (action == null || !context.mounted) return;
    // 搜索是独立的 full-screen route：不关掉它，编辑页会压在搜索框下面，
    // 删完回来也还停在搜索页。
    close(context, null);
    switch (action) {
      case 'edit':
        await onEditEntry?.call(item);
      case 'delete':
        await onDeleteEntry?.call(item);
    }
  }

  /// 搜索框下方的前缀提示（空查询时显示）。
  Widget _buildPrefixesHint(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Icon(
                Icons.tips_and_updates_outlined,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              // Expanded：Row 里的 Text 不加就会撑破。
              Expanded(
                child: Text(
                  l10n.searchPrefixesHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── 条目操作浮窗（列表 + 搜索共用）──────────────────────

/// 条目右键 / ⋮ 的浮窗菜单（编辑 / 删除），返回 `'edit'` / `'delete'` / null。
///
/// 抽成顶层函数的原因：保险库列表与搜索页（`VaultSearchDelegate`，独立的
/// full-screen route）必须弹**同一个**菜单 —— 文案、图标、危险色不能分叉。
/// 用 `showMenu` 而不是 `showModalBottomSheet`：桌面用户对右键的预期是光标旁
/// 的小菜单，底部弹窗还要把视线移到屏幕底部（用户明确否决过）。
Future<String?> _showEntryContextMenu(
  BuildContext context,
  Offset globalPosition,
) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final overlay = Overlay.of(context).context.findRenderObject();
  final overlaySize =
      overlay is RenderBox ? overlay.size : MediaQuery.sizeOf(context);
  final localPosition = overlay is RenderBox
      ? overlay.globalToLocal(globalPosition)
      : globalPosition;

  return showMenu<String>(
    context: context,
    // 点在哪里就从哪里向右下展开；靠右边时 Flutter 会自动翻转。
    position: RelativeRect.fromLTRB(
      localPosition.dx,
      localPosition.dy,
      overlaySize.width - localPosition.dx,
      overlaySize.height - localPosition.dy,
    ),
    items: [
      PopupMenuItem<String>(
        value: 'edit',
        child: Row(
          children: [
            Icon(
              Icons.edit_outlined,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Text(l10n.entryActionEdit),
          ],
        ),
      ),
      PopupMenuItem<String>(
        value: 'delete',
        child: Row(
          children: [
            Icon(
              Icons.delete_outline,
              size: 20,
              color: theme.colorScheme.error,
            ),
            const SizedBox(width: 12),
            Text(
              l10n.delete,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
        ),
      ),
    ],
  );
}

/// 侧边栏「本会话免询问读取」的全局指示（H4 的"常驻指示"）。
///
/// 只在**确实存在** standing read 的配对时出现；点进去是智能体访问页（那里有
/// 逐配对的撤销按钮）。数据在"本路由重新成为当前路由"时刷新：用户在设置页撤销
/// 完返回保险库，这一行必须跟着消失 —— 否则常驻指示本身就成了误导。
class _AgentStandingReadIndicator extends ConsumerStatefulWidget {
  const _AgentStandingReadIndicator();

  @override
  ConsumerState<_AgentStandingReadIndicator> createState() =>
      _AgentStandingReadIndicatorState();
}

class _AgentStandingReadIndicatorState
    extends ConsumerState<_AgentStandingReadIndicator> {
  List<Map<String, dynamic>> _standing = const [];
  bool _wasCurrent = false;
  bool _fetching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `ModalRoute.isCurrent` 变化时会被通知：从设置页 pop 回保险库、或从本页
    // push 出去再回来，都会重新拉一次真实状态（核心不会为 clearStandingRead
    // 广播主题，UI 只能这样对齐）。
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (isCurrent && !_wasCurrent) {
      _wasCurrent = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    } else if (!isCurrent) {
      _wasCurrent = false;
    }
  }

  Future<void> _refresh() async {
    if (!mounted || _fetching) return;
    _fetching = true;
    try {
      final pairings = await ref.read(vaultApiProvider).listAgentPairings();
      if (!mounted) return;
      final standing = [
        for (final pairing in pairings)
          if (pairing['standingRead'] == true) pairing,
      ];
      // 只在"哪些配对"变了时重建，避免每次回前台都白白刷新侧边栏。
      final before = _standing.map((pairing) => pairing['id']).join('|');
      final after = standing.map((pairing) => pairing['id']).join('|');
      if (before != after) {
        setState(() => _standing = standing);
      }
    } catch (_) {
      // 核心暂时不可用：保留上一次显示，下次回前台再刷，不编造"已撤销"。
    } finally {
      _fetching = false;
    }
  }

  Future<void> _openAgentAccess() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AgentAccessScreen()),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_standing.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final names = _standing
        .map((pairing) => pairing['nickname'] as String? ?? '')
        .where((name) => name.isNotEmpty)
        .join('、');
    return ListTile(
      leading: Icon(
        Icons.visibility_outlined,
        color: theme.colorScheme.tertiary,
      ),
      title: Text(
        l10n.agentStandingReadTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        l10n.agentStandingReadBanner(names),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: _openAgentAccess,
    );
  }
}
