import 'package:easypass/adapters/android_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Android 单进程启动的数据目录解析：正常路径 + 三条 fail-closed 路径。
///
/// 测试跑在 Windows 上，所以用 [resolveAndroidDataDirectory] 的
/// `debugForceAndroid` 参数覆盖平台判断；通道本身用测试 messenger 打桩。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.easypass.app/paths');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('Android 正常返回路径时包装成 Directory', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getDataDirectory');
      return r'C:\mock\no_backup';
    });

    final directory =
        await resolveAndroidDataDirectory(debugForceAndroid: true);

    expect(directory, isNotNull);
    expect(directory!.path, r'C:\mock\no_backup');
  });

  test('非 Android 返回 null（桌面不碰通道）', () async {
    final directory =
        await resolveAndroidDataDirectory(debugForceAndroid: false);

    expect(directory, isNull);
  });

  test('MissingPluginException 转成 StateError（fail closed）', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw MissingPluginException('没有原生实现');
    });

    await expectLater(
      resolveAndroidDataDirectory(debugForceAndroid: true),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('MissingPluginException'),
        ),
      ),
    );
  });

  test('空串转成 StateError（绝不回退到临时目录）', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => '');

    await expectLater(
      resolveAndroidDataDirectory(debugForceAndroid: true),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('为空'),
        ),
      ),
    );
  });
}
