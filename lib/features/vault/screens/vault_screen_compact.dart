import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../client/api_providers.dart';
import '../../../data/models/entry_type.dart';
import '../../../data/models/vault_item.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/vault_provider.dart';
import '../widgets/entry_type_bits.dart';
import 'vault_screen.dart' show VaultSearchDelegate;

/// 窄屏（<720dp）的保险库主页：顶部 AppBar + 条目列表 + 底部导航 + FAB。
///
/// 与桌面页拆成两个 widget，而不是在一套 Row 里硬塞响应式分支：桌面分支的
/// widget 树（248px 侧边栏、顶部工具栏、类型 chips）是既有测试与用户习惯的
/// 契约，手机布局需要完全不同的骨架（AppBar / 底部导航 / 长按菜单）。
class VaultScreenCompact extends ConsumerWidget {
  const VaultScreenCompact({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final showFavorites = ref.watch(showFavoritesProvider);
    final folderName = ref.watch(selectedFolderNameProvider);
    final selectedType = ref.watch(selectedEntryTypeProvider);
    // 与桌面共用同一条流：文件夹 + 类型 + 收藏的叠加过滤由 provider 负责。
    final entriesAsync = ref.watch(filteredVaultEntriesProvider);

    final title = showFavorites
        ? l10n.favoritesTitle
        : (folderName ?? l10n.allItems);

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: l10n.searchTooltip,
            onPressed: () {
              showSearch(
                context: context,
                delegate: VaultSearchDelegate(
                  searchHint: l10n.searchHint,
                  onEditEntry: (item) async =>
                      context.push('/vault/edit/${item.id}'),
                  onDeleteEntry: (item) =>
                      _confirmDeleteEntry(context, ref, item),
                ),
              );
            },
          ),
          // AppBar 溢出菜单：回收站与锁定是全局动作，底部导航放不下也不该
          // 藏到列表里；PopupMenuButton 在手机上就是标准的 overflow。
          PopupMenuButton<String>(
            key: const ValueKey('compactAppBarMenu'),
            tooltip: l10n.entryActions,
            icon: const Icon(Icons.more_vert),
            onSelected: (action) {
              switch (action) {
                case 'trash':
                  context.push('/vault/trash');
                case 'lock':
                  // authProvider 监听核心的 sessionEvents：核心锁库后会推
                  // locked 事件，UI 状态与路由自动回锁屏，这里不需要手动 go。
                  ref.read(vaultApiProvider).lock();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                key: const ValueKey('compactMenuTrash'),
                value: 'trash',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Text(l10n.trashTitle),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                key: const ValueKey('compactMenuLock'),
                value: 'lock',
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Text(l10n.lockTooltip),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      // FAB 放 body 的 Stack 里（与桌面同一约定）：Scaffold 不会把它抬高
      // floating SnackBar 的落点，提示气泡才会真正贴底。
      body: Stack(
        children: [
          SafeArea(
            // AppBar 已经处理顶部安全区，这里只需要处理左右 / 底部。
            top: false,
            child: _buildEntriesArea(context, ref, entriesAsync, selectedType),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              key: const ValueKey('compactAddEntry'),
              onPressed: () => context.push('/vault/add'),
              tooltip: l10n.add,
              child: const Icon(Icons.add),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        key: const ValueKey('compactBottomNav'),
        // 本页只属于「条目」tab；生成器 / 健康 / 设置是独立路由，离开本页后
        // 由各自页面承担导航，所以这里固定高亮第 0 项。
        selectedIndex: 0,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.inventory_2),
            label: l10n.navItems,
            tooltip: l10n.allItems,
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_fix_high),
            label: l10n.navGenerator,
            tooltip: l10n.generatorTooltip,
          ),
          NavigationDestination(
            icon: const Icon(Icons.health_and_safety_outlined),
            label: l10n.navHealth,
            tooltip: l10n.healthReport,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            label: l10n.settings,
            tooltip: l10n.settings,
          ),
        ],
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/vault');
            // 非 0 项用 push：生成器 / 健康 / 设置页的 AppBar 自动出现返回
            // 箭头，Android 系统返回键也能回到保险库，不会把保险库从栈里替换掉。
            case 1:
              context.push('/generator');
            case 2:
              context.push('/health');
            case 3:
              context.push('/settings');
          }
        },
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline,
                  size: 64, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(
                l10n.failedToLoadVault(error.toString()),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  // 与桌面一致：列表由三个 provider 叠加，出错时三个都重取。
                  ref.invalidate(vaultEntriesProvider);
                  ref.invalidate(vaultFavoritesProvider);
                  ref.invalidate(filteredVaultEntriesProvider);
                },
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return _buildEmptyState(context, l10n, selectedType);
        }
        return ListView.builder(
          // 底部留出 FAB 的高度，最后一条不会被按钮挡住。
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _buildEntryTile(context, ref, item);
          },
        );
      },
    );
  }

  Widget _buildEntryTile(BuildContext context, WidgetRef ref, VaultItem item) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final accent = EntryTypeBits.color(item.type);
    final subtitle = item.subtitle;

    return ListTile(
      key: ValueKey('compactEntry-${item.id}'),
      leading: CircleAvatar(
        backgroundColor: accent.withValues(alpha: 0.14),
        child: Icon(EntryTypeBits.icon(item.type), color: accent, size: 22),
      ),
      title: Text(
        item.name,
        style: theme.textTheme.titleMedium,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      // 第三路径：除了点整行和长按，⋮ 也给出编辑/收藏/删除菜单；
      // AGENTS.md 要求长按只能是第三条路径，鼠标/触屏用户都要有可见入口。
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.isFavorite)
            const Icon(Icons.star, color: Colors.amber, size: 20),
          PopupMenuButton<String>(
            key: ValueKey('compactEntryMenu-${item.id}'),
            tooltip: l10n.entryActions,
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (action) =>
                _handleEntryAction(context, ref, item, action),
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Text(l10n.entryActionEdit),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'favorite',
                child: Row(
                  children: [
                    Icon(
                      item.isFavorite ? Icons.star : Icons.star_border,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Text(item.isFavorite ? l10n.unfavorite : l10n.favorite),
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
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.delete,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      onTap: () => context.push('/vault/entry/${item.id}'),
      onLongPress: () => _showEntryActions(context, ref, item),
    );
  }

  /// 空态文案与桌面完全一致：选了类型时说清"哪个类型为空"。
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

  /// 长按条目：底部弹窗（编辑 / 收藏切换 / 删除）。
  ///
  /// 手机没有右键，长按就是列表项的"上下文菜单"入口；用 bottom sheet 而不是
  /// showMenu，手指不需要够到列表项旁边的小坐标。
  Future<void> _showEntryActions(
    BuildContext context,
    WidgetRef ref,
    VaultItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Icon(EntryTypeBits.icon(item.type), size: 20),
                  const SizedBox(width: 8),
                  // 条目名是用户输入，必须 Expanded 才能走 ellipsis。
                  Expanded(
                    child: Text(
                      item.name,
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
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.entryActionEdit),
              onTap: () => Navigator.pop(sheetContext, 'edit'),
            ),
            ListTile(
              leading: Icon(item.isFavorite ? Icons.star : Icons.star_border),
              title: Text(
                item.isFavorite ? l10n.unfavorite : l10n.favorite,
              ),
              onTap: () => Navigator.pop(sheetContext, 'favorite'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: theme.colorScheme.error),
              title: Text(
                l10n.delete,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (action == null || !context.mounted) return;
    await _handleEntryAction(context, ref, item, action);
  }

  /// 条目操作（⋮ 菜单与长按 BottomSheet 共用同一套动作）。
  Future<void> _handleEntryAction(
    BuildContext context,
    WidgetRef ref,
    VaultItem item,
    String action,
  ) async {
    switch (action) {
      case 'edit':
        context.push('/vault/edit/${item.id}');
      case 'favorite':
        await _toggleFavorite(context, ref, item);
      case 'delete':
        await _confirmDeleteEntry(context, ref, item);
    }
  }

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    VaultItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // 写路径由核心广播 items 主题，列表会自动重取，不需要手动 invalidate。
      await ref
          .read(vaultApiProvider)
          .saveItem(item.copyWith(isFavorite: !item.isFavorite));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.failedWithError('$error'))),
      );
    }
  }

  /// 删除 = 移入回收站，并给一次「撤销」机会（与桌面列表语义一致）。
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
}
