import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easypass/adapters/secure_clipboard.dart';

/// SecureClipboard 的移动端计时行为：
/// 1) 写入一次，45 秒后写空串一次；
/// 2) 连续复制时旧计时器被取消，只有第二次复制能触发清空；
/// 3) 桌面（forceMobile: false）只写入、不自动清空。
///
/// 测试本身跑在 Windows 上，所以走 [copySecretForTest] 的 forceMobile 重载
/// 来覆盖移动分支；计时器由 flutter_test 的 fake async 驱动。
void main() {
  List<String?> installClipboardRecorder(WidgetTester tester) {
    final writes = <String?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        writes.add((call.arguments as Map)['text'] as String?);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    addTearDown(SecureClipboard.resetForTest);
    return writes;
  }

  testWidgets('移动端复制 45 秒后清空一次剪贴板', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final writes = installClipboardRecorder(tester);

    await copySecretForTest('secret-1', forceMobile: true);
    expect(writes, ['secret-1']);

    // 44 秒时还不应清空。
    await tester.pump(const Duration(seconds: 44));
    expect(writes, ['secret-1']);

    // 第 45 秒触发清空；再 pump 一次让 Clipboard.setData 的 Future 完成。
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(writes, ['secret-1', '']);
  });

  testWidgets('连续两次复制只由第二次的计时器清空一次', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final writes = installClipboardRecorder(tester);

    await copySecretForTest('first', forceMobile: true);
    await tester.pump(const Duration(seconds: 30));

    // 第二次复制会取消第一次的计时器，并从此刻重新计时 45 秒。
    await copySecretForTest('second', forceMobile: true);
    await tester.pump(const Duration(seconds: 15)); // 距第一次已 45 秒
    expect(writes, ['first', 'second']);

    await tester.pump(const Duration(seconds: 30)); // 距第二次 45 秒
    await tester.pump();
    expect(writes.where((value) => value == '').length, 1);
    expect(writes, ['first', 'second', '']);
  });

  testWidgets('桌面分支只写入、不启动自动清空', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final writes = installClipboardRecorder(tester);

    await copySecretForTest('desktop', forceMobile: false);
    await tester.pump(const Duration(seconds: 60));
    await tester.pump();

    expect(writes, ['desktop']);
  });
}
