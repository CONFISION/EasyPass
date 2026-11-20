import 'package:drift/native.dart';
import 'package:easypass/adapters/biometric_unlock.dart';
import 'package:easypass/adapters/local_vault_api.dart';
import 'package:easypass/core/storage/secret_store.dart';
import 'package:easypass/data/database/database.dart';
import 'package:easypass/data/models/entry_fields.dart';
import 'package:easypass/data/models/entry_type.dart';
import 'package:easypass/data/models/vault_item.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthenticator implements BiometricAuthenticator {
  bool authenticateResult = true;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> authenticate({required String reason}) async =>
      authenticateResult;
}

/// LocalVaultApi 的生物识别接线：真实 SQLite + 真实 PBKDF2，只有生物识别
/// 插件用假实现（测试环境没有系统 BiometricPrompt）。
void main() {
  late AppDatabase db;
  late LocalVaultApi api;
  late InMemorySecretStore secretStore;
  late _FakeAuthenticator authenticator;

  const password = 'correct horse battery';
  const newPassword = 'another strong passphrase';

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    api = await LocalVaultApi.openWithDatabase(
      db,
      idleTimeout: const Duration(minutes: 5),
    );
    secretStore = InMemorySecretStore();
    authenticator = _FakeAuthenticator();
  });

  tearDown(() async {
    await api.dispose();
  });

  VaultItem loginEntry() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return VaultItem(
      id: 'entry-1',
      type: EntryType.login,
      name: 'GitHub',
      login: LoginData(
        url: 'https://github.com',
        username: 'alice',
        password: 'secret',
      ),
      createdAt: now,
      updatedAt: now,
    );
  }

  test('开启生物识别后锁定，再用生物识别解锁能正常读条目', () async {
    await api.setMasterPassword(password, password);
    await api.saveItem(loginEntry());
    api.attachBiometricStore(
      BiometricUnlockStore(
        secretStore: secretStore,
        authenticator: authenticator,
      ),
    );

    expect(await api.biometricAvailable, isTrue);
    expect(await api.biometricEnrolled, isFalse);
    expect(await api.enableBiometricUnlock(), isTrue);
    expect(await api.biometricEnrolled, isTrue);

    await api.lock();
    expect((await api.authSnapshot()).isLocked, isTrue);

    expect(await api.unlockWithBiometric(), isTrue);
    final items = await api.listItems();
    expect(items, hasLength(1));
    expect(items.single.loginOrEmpty.password, 'secret');
  });

  test('改主密码后 biometricEnrolled 变 false', () async {
    await api.setMasterPassword(password, password);
    api.attachBiometricStore(
      BiometricUnlockStore(
        secretStore: secretStore,
        authenticator: authenticator,
      ),
    );
    expect(await api.enableBiometricUnlock(), isTrue);
    expect(await api.biometricEnrolled, isTrue);

    await api.changeMasterPassword(
      currentPassword: password,
      newPassword: newPassword,
      confirmPassword: newPassword,
    );

    expect(await api.biometricEnrolled, isFalse);
    expect(secretStore.values, isEmpty);
  });
}
