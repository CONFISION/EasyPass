import 'dart:convert';
import 'dart:typed_data';

import 'package:easypass/adapters/biometric_unlock.dart';
import 'package:easypass/core/storage/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// 生物识别适配层：认证门禁、base64 存取、fail-closed 路径。
class FakeAuthenticator implements BiometricAuthenticator {
  FakeAuthenticator({this.available = true});

  bool available;
  bool authenticateResult = true;
  int authenticateCalls = 0;
  String? lastReason;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate({required String reason}) async {
    authenticateCalls++;
    lastReason = reason;
    return authenticateResult;
  }
}

void main() {
  late InMemorySecretStore secretStore;
  late FakeAuthenticator authenticator;
  late BiometricUnlockStore store;

  final vaultKey = Uint8List.fromList(
    List<int>.generate(32, (index) => index),
  );

  setUp(() {
    secretStore = InMemorySecretStore();
    authenticator = FakeAuthenticator();
    store = BiometricUnlockStore(
      secretStore: secretStore,
      authenticator: authenticator,
    );
  });

  test('enroll 认证通过后把 vaultKey 的 base64 写入 SecretStore', () async {
    expect(await store.enroll(vaultKey), isTrue);

    expect(await store.isEnrolled, isTrue);
    expect(
      secretStore.values[BiometricUnlockStore.storageKey],
      base64Encode(vaultKey),
    );
    expect(authenticator.lastReason, '启用生物识别解锁');
  });

  test('enroll 认证失败返回 false 且不写入任何东西', () async {
    authenticator.authenticateResult = false;

    expect(await store.enroll(vaultKey), isFalse);

    expect(secretStore.values, isEmpty);
    expect(await store.isEnrolled, isFalse);
    expect(authenticator.authenticateCalls, 1);
  });

  test('unlock 认证失败返回 null', () async {
    await store.enroll(vaultKey);
    authenticator.authenticateResult = false;

    expect(await store.unlock(), isNull);
    expect(authenticator.authenticateCalls, 2);
  });

  test('unlock 成功还原原始 vaultKey', () async {
    await store.enroll(vaultKey);

    final restored = await store.unlock();

    expect(restored, isNotNull);
    expect(restored, equals(vaultKey));
    expect(authenticator.lastReason, '解锁 EasyPass');
  });

  test('disable 清空已保存的凭据', () async {
    await store.enroll(vaultKey);
    expect(await store.isEnrolled, isTrue);

    await store.disable();

    expect(await store.isEnrolled, isFalse);
    expect(secretStore.values, isEmpty);
  });

  test('未录入时 unlock 返回 null（认证仍先执行）', () async {
    expect(await store.unlock(), isNull);
    expect(authenticator.authenticateCalls, 1);
  });

  test('存档不是 32 字节时返回 null', () async {
    secretStore.values[BiometricUnlockStore.storageKey] = base64Encode(
      Uint8List.fromList(List<int>.filled(8, 1)),
    );

    expect(await store.unlock(), isNull);
  });

  test('isAvailable 透传 authenticator 的能力判断', () async {
    authenticator.available = false;
    expect(await store.isAvailable, isFalse);

    authenticator.available = true;
    expect(await store.isAvailable, isTrue);
  });
}
