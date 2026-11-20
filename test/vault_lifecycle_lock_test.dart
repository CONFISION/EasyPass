import 'dart:async';

import 'package:easypass/adapters/app_activity_guard.dart';
import 'package:easypass/app.dart';
import 'package:easypass/client/api_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_vault_api.dart';

/// 生命周期锁回归：
/// 1) 普通 paused 立即锁；
/// 2) 系统文件选择器（AppActivityGuard 豁免）期间不立刻锁；
/// 3) 豁免超过宽限期（60s）必须补锁 —— 否则用户在 picker 里按 Home 出去，
///    保险库会一直保持解锁。
void main() {
  Future<FakeVaultApi> pumpLock(WidgetTester tester) async {
    final fake = FakeVaultApi(initialStatus: 'unlocked');
    addTearDown(fake.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultApiProvider.overrideWithValue(fake)],
        child: const VaultLifecycleLock(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox.shrink(),
          ),
        ),
      ),
    );
    return fake;
  }

  void goToPaused(WidgetTester tester) {
    // 测试 binding 的初始生命周期可能是 null；按真实状态机完整走一遍
    // （resumed → inactive → hidden → paused），让 AppLifecycleListener
    // 收到合法的 paused 转换。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  }

  testWidgets('paused 时立即调用 VaultApi.lock()', (tester) async {
    final fake = await pumpLock(tester);
    expect(fake.called('lock'), isFalse);

    goToPaused(tester);
    await tester.pump();

    expect(fake.called('lock'), isTrue);
    expect(fake.status, 'locked', reason: '锁调用必须落到 VaultApi 上');
  });

  testWidgets('文件选择器豁免期内不锁，超过宽限期补锁', (tester) async {
    final fake = await pumpLock(tester);

    // 模拟一次"外部 Activity"调用：guard 一直挂着，直到 picker 返回。
    final picker = Completer<void>();
    final guarded = AppActivityGuard.run(() => picker.future);
    expect(AppActivityGuard.isExpectingPause, isTrue);

    goToPaused(tester);
    await tester.pump();
    expect(fake.called('lock'), isFalse, reason: 'picker 期间不应该立刻锁');

    // 用户在 picker 里按 Home 走了：超过宽限期必须补锁。
    await tester.pump(const Duration(seconds: 61));
    expect(fake.called('lock'), isTrue, reason: '超过豁免上限必须锁库');

    picker.complete();
    await guarded;
    expect(AppActivityGuard.isExpectingPause, isFalse);
  });
}
