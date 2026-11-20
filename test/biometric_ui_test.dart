import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easypass/client/api_providers.dart';
import 'package:easypass/features/auth/screens/lock_screen.dart';
import 'package:easypass/l10n/app_localizations.dart';

import 'fake_vault_api.dart';

/// M5-B 生物识别 UI：
/// FakeVaultApi 不是 LocalVaultApi，biometricUnlockProvider 为 null，
/// 因此桌面 / 不支持的 API 必须完全看不到指纹入口。
void main() {
  late FakeVaultApi api;

  setUp(() {
    api = FakeVaultApi(initialStatus: 'locked');
  });

  tearDown(() {
    api.dispose();
  });

  Future<void> pumpLockScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const LockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('FakeVaultApi 下锁屏不显示指纹解锁按钮', (tester) async {
    await pumpLockScreen(tester);

    final l10n = AppLocalizations.of(tester.element(find.byType(LockScreen)));
    expect(find.byIcon(Icons.fingerprint), findsNothing);
    expect(find.widgetWithText(FilledButton, l10n.unlock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
