import 'package:drift/native.dart';
import 'package:easypass/adapters/local_vault_api.dart';
import 'package:easypass/client/vault_api.dart';
import 'package:easypass/data/database/database.dart';
import 'package:easypass/data/models/entry_fields.dart';
import 'package:easypass/data/models/entry_type.dart';
import 'package:easypass/data/models/vault_item.dart';
import 'package:easypass/protocol/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单进程（移动端）实现的端到端用例：**真实 SQLite + 真实 PBKDF2**。
///
/// 这里刻意不 mock 加密与仓储：这套实现的价值就在于"和桌面的核心用同一套
/// 数据层"，用假的就把最该验的东西替掉了。
void main() {
  late AppDatabase db;
  late LocalVaultApi api;

  const password = 'correct horse battery';
  const newPassword = 'another strong passphrase';

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    api = await LocalVaultApi.openWithDatabase(
      db,
      idleTimeout: const Duration(minutes: 5),
    );
  });

  tearDown(() async {
    await api.dispose();
  });

  VaultItem loginEntry({
    String id = 'entry-1',
    String name = 'GitHub',
    String secret = 'p@ssw0rd!',
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return VaultItem(
      id: id,
      type: EntryType.login,
      name: name,
      login: LoginData(
        url: 'https://github.com',
        username: 'alice',
        password: secret,
      ),
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> unlockFresh() async {
    await api.setMasterPassword(password, password);
    await api.lock();
  }

  test('空库是 firstRun；设主密码后进入 unlocked', () async {
    final before = await api.authSnapshot();
    expect(before.isFirstRun, isTrue);
    expect(before.hasAuthMaterial, isFalse);

    await api.setMasterPassword(password, password);
    final after = await api.authSnapshot();
    expect(after.isUnlocked, isTrue);
    expect(after.hasAuthMaterial, isTrue);
  });

  test('短密码与两次不一致都会被拒', () async {
    await expectLater(
      api.setMasterPassword('short', 'short'),
      throwsA(isA<VaultApiException>()),
    );
    await expectLater(
      api.setMasterPassword(password, 'different pass'),
      throwsA(isA<VaultApiException>()),
    );
  });

  test('保存条目后能读回明文，但库里落的是密文', () async {
    await api.setMasterPassword(password, password);
    final id = await api.saveItem(loginEntry());
    expect(id, 'entry-1');

    final items = await api.listItems();
    expect(items, hasLength(1));
    expect(items.single.name, 'GitHub');
    expect(items.single.loginOrEmpty.password, 'p@ssw0rd!');
    expect(items.single.loginOrEmpty.username, 'alice');

    // 落库检查：密码列必须是密文，条目名是明文（列表要能不解密就显示）。
    final row = await db.getEntryById('entry-1');
    expect(row, isNotNull);
    expect(row!.passwordEncrypted, isNot(contains('p@ssw0rd!')));
    expect(row.name, 'GitHub');
  });

  test('锁定后读写都报 locked', () async {
    await api.setMasterPassword(password, password);
    await api.saveItem(loginEntry());
    await api.lock();

    expect(await api.authSnapshot(), predicate<AuthSnapshot>((s) => s.isLocked));
    await expectLater(
      api.listItems(),
      throwsA(
        predicate<VaultApiException>((e) => e.code == ErrorCodes.locked),
      ),
    );
  });

  test('错误主密码拒绝，正确主密码能读回旧条目（密钥真的落盘了）', () async {
    await unlockFresh();
    await api.unlock(password);
    await api.saveItem(loginEntry());
    await api.lock();

    await expectLater(
      api.unlock('wrong password'),
      throwsA(
        predicate<VaultApiException>((e) => e.code == ErrorCodes.unauthorized),
      ),
    );

    await api.unlock(password);
    final items = await api.listItems();
    expect(items.single.loginOrEmpty.password, 'p@ssw0rd!');
  });

  test('重建实例（模拟杀进程后重开）用主密码仍能打开同一个库', () async {
    await api.setMasterPassword(password, password);
    await api.saveItem(loginEntry());
    await api.lock();

    final reopened = await LocalVaultApi.openWithDatabase(db);
    expect((await reopened.authSnapshot()).isLocked, isTrue);
    await reopened.unlock(password);
    final items = await reopened.listItems();
    expect(items, hasLength(1));
    expect(items.single.loginOrEmpty.password, 'p@ssw0rd!');
    await reopened.session.dispose();
  });

  test('删除进回收站、恢复回来、再彻底删除', () async {
    await api.setMasterPassword(password, password);
    await api.saveItem(loginEntry());

    await api.deleteItem('entry-1');
    expect(await api.listItems(), isEmpty);
    expect(await api.listTrash(), hasLength(1));

    await api.restoreItem('entry-1');
    expect(await api.listItems(), hasLength(1));
    expect(await api.listTrash(), isEmpty);

    await api.deleteItem('entry-1');
    await api.permanentlyDeleteItem('entry-1');
    expect(await api.listTrash(), isEmpty);
    await expectLater(
      api.restoreItem('entry-1'),
      throwsA(predicate<VaultApiException>((e) => e.code == ErrorCodes.notFound)),
    );
  });

  test('文件夹：新增、列表、改名、删除后条目解除绑定', () async {
    await api.setMasterPassword(password, password);
    final folderId = await api.addFolder('Work', icon: 'briefcase');

    final folders = await api.listFolders();
    expect(folders, hasLength(1));
    expect(folders.single.name, 'Work');
    expect(folders.single.icon, 'briefcase');

    await api.updateFolder(folderId, name: 'Job');
    expect((await api.listFolders()).single.name, 'Job');

    final now = DateTime.now().millisecondsSinceEpoch;
    await api.saveItem(
      VaultItem(
        id: 'entry-2',
        folderId: folderId,
        type: EntryType.login,
        name: 'Work mail',
        login: const LoginData(username: 'bob'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(await api.countItemsInFolder(folderId), 1);

    await api.removeFolder(folderId);
    expect(await api.listFolders(), isEmpty);
    final item = await api.getItem('entry-2');
    expect(item?.folderId, isNull);
  });

  test('改主密码：整库重加密 + 回锁定 + 旧密码失效 + 新密码能读回', () async {
    await api.setMasterPassword(password, password);
    await api.saveItem(loginEntry());

    final result = await api.changeMasterPassword(
      currentPassword: password,
      newPassword: newPassword,
      confirmPassword: newPassword,
    );
    expect(result.reencrypted, 1);
    expect((await api.authSnapshot()).isLocked, isTrue);

    await expectLater(
      api.unlock(password),
      throwsA(
        predicate<VaultApiException>((e) => e.code == ErrorCodes.unauthorized),
      ),
    );

    await api.unlock(newPassword);
    final items = await api.listItems();
    expect(items.single.loginOrEmpty.password, 'p@ssw0rd!');
  });

  test('清空数据会删条目与文件夹，但保留主密码', () async {
    await api.setMasterPassword(password, password);
    await api.addFolder('Temp');
    await api.saveItem(loginEntry());

    await api.deleteAllData();
    expect(await api.listItems(), isEmpty);
    expect(await api.listFolders(), isEmpty);

    // 主密码还在：重新解锁能进（库是空的）。
    await api.lock();
    await api.unlock(password);
    expect(await api.listItems(), isEmpty);
  });

  test('变更通知：写操作会推 topics', () async {
    await api.setMasterPassword(password, password);
    final received = <String>[];
    final sub = api.changes.listen(received.add);

    await api.saveItem(loginEntry());
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(received, contains(Topics.items));
    expect(received, contains(Topics.folders));
  });

  test('智能体访问在移动端明确不提供', () async {
    final state = await api.agentAccessState();
    expect(state['enabled'], isFalse);
    expect(await api.listAgentPairings(), isEmpty);
    expect(await api.listAgentAudit(), isEmpty);
    await expectLater(
      api.enableAgentAccess(),
      throwsA(
        predicate<VaultApiException>(
          (e) => e.code == ErrorCodes.unsupported,
        ),
      ),
    );
  });
}
