import 'package:flutter_test/flutter_test.dart';

import 'package:easypass/adapters/app_activity_guard.dart';

/// AppActivityGuard 的计数语义：
/// 1) run 执行期间 isExpectingPause 为 true，结束后恢复 false；
/// 2) 嵌套 run 时只有最外层退出才恢复 false；
/// 3) action 抛异常时 finally 也要把计数减回去。
void main() {
  test('run 期间 isExpectingPause 为 true，结束后为 false', () async {
    expect(AppActivityGuard.isExpectingPause, isFalse);

    final value = await AppActivityGuard.run(() async {
      expect(AppActivityGuard.isExpectingPause, isTrue);
      return 42;
    });

    expect(value, 42);
    expect(AppActivityGuard.isExpectingPause, isFalse);
  });

  test('嵌套 run：内层结束后外层仍在预期 pause 中', () async {
    await AppActivityGuard.run(() async {
      expect(AppActivityGuard.isExpectingPause, isTrue);

      await AppActivityGuard.run(() async {
        expect(AppActivityGuard.isExpectingPause, isTrue);
      });

      // 内层的 finally 只减一层，外层仍然有效。
      expect(AppActivityGuard.isExpectingPause, isTrue);
    });

    expect(AppActivityGuard.isExpectingPause, isFalse);
  });

  test('action 抛异常时计数也能恢复', () async {
    await expectLater(
      AppActivityGuard.run<void>(() async {
        expect(AppActivityGuard.isExpectingPause, isTrue);
        throw StateError('boom');
      }),
      throwsA(isA<StateError>()),
    );

    expect(AppActivityGuard.isExpectingPause, isFalse);
  });
}
