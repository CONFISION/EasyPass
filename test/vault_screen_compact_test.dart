import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easypass/client/api_providers.dart';
import 'package:easypass/data/models/entry_fields.dart';
import 'package:easypass/data/models/entry_type.dart';
import 'package:easypass/data/models/vault_item.dart';
import 'package:easypass/features/vault/screens/vault_screen.dart';
import 'package:easypass/l10n/app_localizations.dart';
import 'package:easypass/protocol/codecs.dart' show WireFolder;

import 'fake_vault_api.dart';

/// M2 手机布局回归：
/// 1) 360dp（1080 physical / DPR 3）走 compact 分支：底部导航存在、条目可见、
///    且没有 RenderFlex 溢出（takeException 为 null）；
/// 2) 800dp 走桌面分支：底部导航不存在，原来的两栏布局（侧边栏品牌图标）还在。
void main() {
  late FakeVaultApi api;

  setUp(() {
    api = FakeVaultApi(initialStatus: 'unlocked');
    api.folders['folder-1'] = const WireFolder(
      id: 'folder-1',
      name: '工作',
      icon: 'work',
      createdAt: 0,
      updatedAt: 0,
    );
    api.items['login-1'] = VaultItem(
      id: 'login-1',
      type: EntryType.login,
      name: 'GitHub',
      login: const LoginData(
        url: 'https://github.com',
        username: 'alice',
        password: 'pw-1',
      ),
      createdAt: 0,
      updatedAt: 0,
    );
    api.items['login-2'] = VaultItem(
      id: 'login-2',
      type: EntryType.login,
      name: 'GitLab',
      login: const LoginData(
        url: 'https://gitlab.com',
        username: 'bob',
        password: 'pw-2',
      ),
      createdAt: 0,
      updatedAt: 0,
    );
    api.items['login-3'] = VaultItem(
      id: 'login-3',
      folderId: 'folder-1',
      type: EntryType.login,
      name: '公司 VPN',
      login: const LoginData(
        url: 'https://vpn.example.com',
        username: 'carol',
        password: 'pw-3',
      ),
      createdAt: 0,
      updatedAt: 0,
    );
  });

  tearDown(() {
    api.dispose();
  });

  Future<void> pumpVaultScreen(
    WidgetTester tester, {
    required Size physicalSize,
    required double devicePixelRatio,
  }) async {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const VaultScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('360dp 宽使用 compact 布局并显示条目', (tester) async {
    // 1080 / 3.0 = 360dp，典型窄屏手机。
    await pumpVaultScreen(
      tester,
      physicalSize: const Size(1080, 2400),
      devicePixelRatio: 3.0,
    );

    expect(find.byKey(const ValueKey('compactBottomNav')), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('GitLab'), findsOneWidget);
    expect(find.text('公司 VPN'), findsOneWidget);
    // 列表项存在即说明 filteredVaultEntriesProvider 已被消费。
    expect(find.byKey(const ValueKey('compactEntry-login-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('条目行 ⋮ 菜单显示编辑/删除项', (tester) async {
    await pumpVaultScreen(
      tester,
      physicalSize: const Size(1080, 2400),
      devicePixelRatio: 3.0,
    );

    final l10n = AppLocalizations.of(tester.element(find.byType(VaultScreen)));
    final menu = find.byKey(const ValueKey('compactEntryMenu-login-1'));
    expect(menu, findsOneWidget);
    expect(
      find.descendant(of: menu, matching: find.byIcon(Icons.more_vert)),
      findsOneWidget,
      reason: '条目行必须有可见的 ⋮ 第三路径',
    );

    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text(l10n.entryActionEdit), findsOneWidget);
    expect(find.text(l10n.delete), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('800dp 宽走桌面分支，不显示底部导航', (tester) async {
    // 2400 / 3.0 = 800dp：≥720 的桌面分支。
    await pumpVaultScreen(
      tester,
      physicalSize: const Size(2400, 1800),
      devicePixelRatio: 3.0,
    );

    expect(find.byKey(const ValueKey('compactBottomNav')), findsNothing);
    // 桌面侧边栏的品牌图标在 = 两栏布局确实被渲染。
    expect(find.byIcon(Icons.security), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
