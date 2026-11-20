// 命名参数映射到私有字段（与 core_service/core_actions.dart 同款）。
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../client/vault_api.dart';
import '../core/constants/app_constants.dart';
import '../core/crypto/agent_key_material.dart';
import '../core/crypto/crypto_service.dart';
import '../core/crypto/totp_service.dart';
import '../core/storage/secret_store.dart';
import '../core/storage/vault_meta_secret_store.dart';
import '../data/database/database.dart';
import '../data/models/entry_type.dart';
import '../data/models/vault_item.dart';
import '../data/repositories/vault_repository.dart';
import '../data/services/export_import_service.dart';
import '../data/services/master_password_rotation.dart';
import '../features/health/health_service.dart';
import '../protocol/protocol.dart';

import 'app_activity_guard.dart';
import 'biometric_unlock.dart';
import 'local_vault_session.dart';

/// 单进程（移动端）[VaultApi] 实现：**没有核心进程、没有协议、没有传输层**。
///
/// ## 为什么需要另一个实现
///
/// 桌面版把保险库与密钥关在独立的 AOT 进程里，UI 只能经协议 5 说话。手机上没有
/// 「独立可执行的核心」（App 私有目录带 noexec，也没有让子进程 exec 的入口），
/// 而手机版的产品面只有一个本地密码库：没有浏览器扩展、没有 MCP、没有三域会话。
/// 于是这里直接把 UI 接到与核心**同一套**数据层上：
///
///   - [VaultRepository]：加密/解密只发生在 VaultItemMapper 里；
///   - [MasterPasswordVerifier] / [MasterPasswordRotation]：主密码校验与改密轮换
///     共用同一份实现，不另写第二套判据；
///   - [ExportImportService]：导出导入格式与桌面完全一致（库文件也能互相搬）。
///
/// 换句话说：**换掉的只是「谁持有钥匙」这一层编排，不是数据与加密本身。**
///
/// ## 安全边界（与桌面不同，必须说清）
///
/// 桌面：同一 Windows 账户是边界，UI 拿不到密钥。手机：同一 App 沙箱是边界，
/// 密钥就在 UI 进程内存里 —— 与绝大多数移动端密码管理器一致，但少了「核心进程」
/// 这一道进程隔离。补偿手段在 UI 层：后台即锁、FLAG_SECURE、退出即清钥匙。
class LocalVaultApi implements VaultApi {
  LocalVaultApi._({
    required AppDatabase db,
    required CryptoService cryptoService,
    required LocalVaultSession session,
    required VaultRepository repository,
    required MasterPasswordRotation rotation,
    required ExportImportService exporter,
    required TotpService totpService,
  })  : _db = db,
        _cryptoService = cryptoService,
        _session = session,
        _repository = repository,
        _rotation = rotation,
        _exporter = exporter,
        _totpService = totpService;

  final AppDatabase _db;
  final CryptoService _cryptoService;
  final LocalVaultSession _session;
  final VaultRepository _repository;
  final MasterPasswordRotation _rotation;
  final ExportImportService _exporter;
  final TotpService _totpService;

  final StreamController<String> _changes = StreamController<String>.broadcast();
  final Uuid _uuid = const Uuid();

  /// 移动端生物识别凭据存储；桌面/未注入时为 null。
  BiometricUnlockStore? _biometric;

  bool _hasAuthMaterial = false;

  /// 二次校验的进程内退避（与核心同口径：连续 5 次错 → 冷却 30 秒）。
  int _verifyFailures = 0;
  DateTime? _verifyBlockedUntil;

  /// 打开（或首次创建）本机保险库。
  ///
  /// 校验材料写进库文件的 vault_meta（与桌面 3.0 起一致），所以移动端
  /// **不需要**系统钥匙串参与保险库密钥；flutter_secure_storage 只留给主题等
  /// 非保险库偏好。
  static Future<LocalVaultApi> open({
    AppDatabase? database,
    Duration? idleTimeout,
  }) async {
    final db = database ?? AppDatabase();
    return openWithDatabase(db, idleTimeout: idleTimeout);
  }

  /// 给定数据库直接装配（测试入口，也用于 UI 在 main() 里显式构建）。
  ///
  /// 会把 [VaultMetaSecretStore] 注册到进程级：既有的 CryptoService() 构造点
  /// （导出服务、测试）因此拿到同一份存储。
  static Future<LocalVaultApi> openWithDatabase(
    AppDatabase db, {
    Duration? idleTimeout,
  }) async {
    final store = VaultMetaSecretStore(db);
    SecretStoreRegistry.register(store);
    final cryptoService = CryptoService(secureStorage: store);

    var minutes = idleTimeout?.inMinutes ?? AppConstants.autoLockTimeoutMinutes;
    if (idleTimeout == null) {
      try {
        minutes = await cryptoService.getAutoLockMinutes();
      } catch (_) {
        // 设置读不出来不该让应用起不来：用默认值。
      }
    }
    final session = LocalVaultSession(
      idleTimeout: Duration(minutes: minutes.clamp(1, 60)),
    );

    final repository = VaultRepository(
      db: db,
      cryptoService: cryptoService,
      keyReader: () => session.key,
    );
    final api = LocalVaultApi._(
      db: db,
      cryptoService: cryptoService,
      session: session,
      repository: repository,
      rotation: MasterPasswordRotation(
        db: db,
        cryptoService: cryptoService,
        repository: repository,
      ),
      exporter: ExportImportService(
        db,
        () => session.key ?? (throw const _LockedKeyRequest()),
        repository: repository,
        cryptoService: cryptoService,
      ),
      totpService: TotpService(),
    );
    await api._refreshAuthMaterial();
    return api;
  }

  /// 当前会话（UI 的生命周期锁需要主动 lock()）。
  LocalVaultSession get session => _session;

  /// 注入移动端生物识别凭据存储（main 的移动分支装配）。
  void attachBiometricStore(BiometricUnlockStore store) {
    _biometric = store;
  }

  /// 当前设备是否可以走生物识别。
  Future<bool> get biometricAvailable async {
    final store = _biometric;
    if (store == null) return false;
    return await store.isAvailable;
  }

  /// 是否已经录入生物识别解锁凭据。
  Future<bool> get biometricEnrolled async {
    final store = _biometric;
    if (store == null) return false;
    return await store.isEnrolled;
  }

  /// 用当前已解锁会话的钥匙开启生物识别解锁；未解锁/未注入/认证失败返回 false。
  Future<bool> enableBiometricUnlock() async {
    final store = _biometric;
    final key = _session.key;
    if (store == null || key == null) return false;
    // BiometricPrompt 会让宿主 Activity 进入 paused；用 AppActivityGuard 包住，
    // 否则 VaultLifecycleLock 会在用户按指纹时先把库锁掉，enroll 完回来
    // 发现自己被踢回锁屏。
    return await AppActivityGuard.run(() => store.enroll(key));
  }

  /// 关闭生物识别解锁（删除已存的 vaultKey）。
  Future<void> disableBiometricUnlock() async {
    await _biometric?.disable();
  }

  /// 用生物识别解锁当前会话；认证通过后用读回的钥匙重建会话。
  Future<bool> unlockWithBiometric() async {
    final store = _biometric;
    if (store == null) return false;

    // 同上：认证弹窗期间不触发"退到后台即锁库"。
    final key = await AppActivityGuard.run(() => store.unlock());
    if (key == null) return false;
    try {
      _session.unlock(key);
      _hasAuthMaterial = true;
      return true;
    } finally {
      // LocalVaultSession.unlock 内部复制了一份，这里把临时 buffer 清零。
      key.fillRange(0, key.length, 0);
    }
  }

  /// 释放：清钥匙、关流、关库。进程被杀时等价于「什么都没留下」。
  ///
  /// 幂等：`VaultLifecycleLock` 的 onDetach 与测试的 addTearDown 都可能各调一次，
  /// 第二次必须是无害的 no-op（StreamController / Database 关闭两次会抛出）。
  bool _disposed = false;

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    // 刻意不调用 _biometric?.disable()：生物识别凭据要跨进程保留；
    // 这里只清会话里的内存钥匙（LocalVaultSession.dispose）。
    await _session.dispose();
    await _changes.close();
    try {
      await _db.close();
    } catch (_) {
      // 已经关闭。
    }
  }

  // ─── 会话 / 认证 ────────────────────────────────────────

  @override
  Future<AuthSnapshot> authSnapshot() async {
    await _refreshAuthMaterial();
    final remaining = _session.remaining;
    final status = _session.isUnlocked
        ? 'unlocked'
        : (_hasAuthMaterial ? 'locked' : 'firstRun');
    return AuthSnapshot(
      status: status,
      autoLockMinutes: _session.idleTimeout.inMinutes,
      hasAuthMaterial: _hasAuthMaterial,
      remainingSeconds: remaining?.inSeconds,
    );
  }

  @override
  Future<void> unlock(String password) async {
    final check = await _rotation.verifyCredentials(password);
    if (check == null) {
      if (!await _rotation.verifier.hasStoredCredential()) {
        throw VaultApiException(
          ErrorCodes.needsKeyMigration,
          ErrorMessages.needsKeyMigration,
        );
      }
      throw VaultApiException(ErrorCodes.unauthorized, '主密码不正确');
    }
    final key = await _rotation.recoverPendingRotation(
      check: check,
      providedKey: check.key,
    );
    if (key == null) {
      throw VaultApiException(ErrorCodes.unauthorized, '请改用新的主密码');
    }
    try {
      _session.unlock(key);
    } finally {
      key.fillRange(0, key.length, 0);
      check.key.fillRange(0, check.key.length, 0);
    }
    _hasAuthMaterial = true;
  }

  @override
  Future<void> lock() async {
    _session.lock();
  }

  @override
  Future<void> setMasterPassword(
    String password,
    String confirmPassword,
  ) async {
    if (password != confirmPassword) {
      throw VaultApiException(ErrorCodes.invalidRequest, '两次输入的密码不一致');
    }
    if (password.length < 8) {
      throw VaultApiException(ErrorCodes.invalidRequest, '主密码至少 8 位');
    }
    final salt = _cryptoService.generateSalt();
    final hash = _cryptoService.hashMasterPassword(password, salt);
    final key = _cryptoService.deriveKey(password, salt);
    await _cryptoService.storeKeyMaterial(salt, hash);
    // 钥匙指纹与桌面保持同一键名：将来把库文件搬到桌面打开时，智能体解封能校验。
    await _db.setMeta(
      MasterPasswordRotation.vaultKeyIdMetaKey,
      AgentKeyMaterial.keyId(key),
    );
    _hasAuthMaterial = true;
    try {
      _session.unlock(key);
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }

  @override
  Future<ChangePasswordResult> changeMasterPassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (newPassword != confirmPassword) {
      throw VaultApiException(ErrorCodes.invalidRequest, '两次输入的密码不一致');
    }
    if (newPassword.length < 8) {
      throw VaultApiException(ErrorCodes.invalidRequest, '主密码至少 8 位');
    }

    final check = await _rotation.verifyCredentials(currentPassword);
    if (check == null) {
      throw VaultApiException(ErrorCodes.unauthorized, '当前主密码不正确');
    }
    var oldKey = check.key;
    if (check.hasPendingRotation) {
      final resolved = await _rotation.recoverPendingRotation(
        check: check,
        providedKey: check.key,
      );
      if (resolved == null) {
        throw VaultApiException(ErrorCodes.unauthorized, '请改用新的主密码');
      }
      oldKey = resolved;
    }

    if (!await _repository.encryptionProbeWorks(oldKey)) {
      throw VaultApiException(ErrorCodes.unauthorized, '当前主密码不正确');
    }

    final newSalt = _cryptoService.generateSalt();
    final newKey = _cryptoService.deriveKey(newPassword, newSalt);
    final newHash = _cryptoService.hashMasterPassword(newPassword, newSalt);

    final int reencrypted;
    final bool stored;
    try {
      reencrypted = await _rotation.startRotation(
        oldKey: oldKey,
        newSalt: newSalt,
        newPasswordHash: newHash,
        newKey: newKey,
        // 移动端没有智能体包裹：显式传 null = 该键在事务结束时不存在。
        agentWrap: null,
        vaultKeyId: AgentKeyMaterial.keyId(newKey),
      );
      stored = await _rotation.completeRotation(
        PendingRotation(salt: newSalt, passwordHash: newHash),
      );
    } finally {
      oldKey.fillRange(0, oldKey.length, 0);
      newKey.fillRange(0, newKey.length, 0);
      check.key.fillRange(0, check.key.length, 0);
    }

    // 改完回到锁定态：强制用新密码重新进一次（与桌面语义一致）。
    _session.lock();
    // 旧 vaultKey 已经作废：删掉生物识别存档，避免用旧钥匙"解锁成功"后解密失败。
    await _biometric?.disable();
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
    return ChangePasswordResult(
      keyMaterialPersisted: stored,
      reencrypted: reencrypted,
    );
  }

  @override
  Future<bool> verifyMasterPassword(String password) async {
    final blockedUntil = _verifyBlockedUntil;
    if (blockedUntil != null && DateTime.now().isBefore(blockedUntil)) {
      throw VaultApiException(ErrorCodes.rateLimited, ErrorMessages.rateLimited);
    }
    final ok = await _rotation.verifier.isCorrect(password);
    if (ok) {
      _verifyFailures = 0;
      _verifyBlockedUntil = null;
      return true;
    }
    _verifyFailures++;
    if (_verifyFailures >= 5) {
      _verifyBlockedUntil = DateTime.now().add(const Duration(seconds: 30));
      _verifyFailures = 0;
    }
    return false;
  }

  @override
  Future<void> adoptLegacyKeyMaterial({
    required String salt,
    required String passwordHash,
  }) async {
    if (salt.isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '校验材料不完整');
    }
    await _cryptoService.storeKeyMaterial(salt, passwordHash);
    await _refreshAuthMaterial();
    if (!_hasAuthMaterial) {
      throw VaultApiException(ErrorCodes.storageError, '校验材料写入失败');
    }
  }

  @override
  Future<void> setAutoLockMinutes(int minutes) async {
    final clamped = minutes.clamp(1, 60);
    await _cryptoService.setAutoLockMinutes(clamped);
    _session.setIdleTimeout(Duration(minutes: clamped));
  }

  @override
  Future<void> touchActivity() async {
    _session.touch();
  }

  @override
  Stream<String> get sessionEvents => _session.events;

  // ─── 读 ────────────────────────────────────────────────

  @override
  Future<List<VaultItem>> listItems({
    String? folderId,
    EntryType? type,
    bool favoritesOnly = false,
  }) async {
    _requireUnlocked();
    return _repository.getItems(
      folderId: folderId,
      type: type,
      favoritesOnly: favoritesOnly,
    );
  }

  @override
  Future<VaultItem?> getItem(String id) async {
    _requireUnlocked();
    return _repository.getItem(id);
  }

  @override
  Future<List<WireFolder>> listFolders() async {
    _requireUnlocked();
    final folders = await _repository.getFolders();
    return [
      for (final folder in folders)
        WireFolder(
          id: folder.id,
          name: folder.name,
          icon: folder.icon ?? 'folder',
          createdAt: folder.createdAt,
          updatedAt: folder.updatedAt,
        ),
    ];
  }

  @override
  Future<List<VaultItem>> searchItems(String query) async {
    _requireUnlocked();
    if (query.trim().isEmpty) return const [];
    return _repository.searchItems(query);
  }

  @override
  Future<int> countItemsInFolder(String folderId) async {
    _requireUnlocked();
    return _repository.countItemsInFolder(folderId);
  }

  @override
  Future<Map<String, dynamic>> healthReport() async {
    _requireUnlocked();
    final items = await _repository.getItems(type: EntryType.login);
    final report = HealthService.analyze([
      for (final item in items) HealthEntry.fromItem(item),
    ]);
    return {
      'totalEntries': report.totalEntries,
      'score': report.score,
      'level': report.level.name,
      'reusedGroupCount': report.reusedGroupCount,
      'weakPasswords': [
        for (final issue in report.weakPasswords)
          {
            'entryId': issue.entryId,
            'entryName': issue.entryName,
            'reason': issue.reason.name,
          },
      ],
      'reusedPasswords': [
        for (final issue in report.reusedPasswords)
          {
            'entryId': issue.entryId,
            'entryName': issue.entryName,
            'sharedCount': issue.sharedCount,
          },
      ],
      'noTotpEntries': [
        for (final issue in report.noTotpEntries)
          {'entryId': issue.entryId, 'entryName': issue.entryName},
      ],
      'noUrlEntries': [
        for (final issue in report.noUrlEntries)
          {'entryId': issue.entryId, 'entryName': issue.entryName},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> getTotp(String entryId) async {
    _requireUnlocked();
    final item = await _repository.getItem(entryId);
    if (item == null || !item.isLogin) {
      throw VaultApiException(ErrorCodes.notFound, ErrorMessages.notFound);
    }
    final secret = item.loginOrEmpty.totpSecret;
    if (secret.isEmpty) {
      throw VaultApiException(ErrorCodes.notFound, '该条目没有 TOTP');
    }
    const period = 30;
    return {
      'code': _totpService.generateTotp(secret, period: period),
      'period': period,
      'remainingSeconds': _totpService.getRemainingSeconds(period: period),
    };
  }

  // ─── 写 ────────────────────────────────────────────────

  @override
  Future<String> saveItem(VaultItem item) async {
    _requireUnlocked();
    if (item.name.trim().isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '标题不能为空');
    }
    await _repository.saveItem(item);
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
    return item.id;
  }

  @override
  Future<void> deleteItem(String id) async {
    _requireUnlocked();
    if (id.isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '缺少 id');
    }
    if (!await _repository.deleteItem(id)) {
      throw VaultApiException(ErrorCodes.notFound, '条目不存在或已在回收站');
    }
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
  }

  @override
  Future<List<VaultItem>> listTrash() async {
    _requireUnlocked();
    return _repository.getTrashedItems();
  }

  @override
  Future<void> restoreItem(String id) async {
    _requireUnlocked();
    if (!await _repository.restoreItem(id)) {
      throw VaultApiException(ErrorCodes.notFound, '回收站里没有这个条目');
    }
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
  }

  @override
  Future<void> permanentlyDeleteItem(String id) async {
    _requireUnlocked();
    if (!await _repository.permanentlyDeleteItem(id)) {
      throw VaultApiException(ErrorCodes.notFound, '回收站里没有这个条目');
    }
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
  }

  @override
  Future<int> emptyTrash() async {
    _requireUnlocked();
    final deleted = await _repository.emptyTrash();
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
    return deleted;
  }

  @override
  Future<String> addFolder(String name, {String icon = 'folder'}) async {
    _requireUnlocked();
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '文件夹名不能为空');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = _uuid.v4();
    await _repository.addFolder(
      FoldersCompanion.insert(
        id: id,
        name: trimmed,
        icon: Value(icon),
        createdAt: now,
        updatedAt: now,
      ),
    );
    _notify({Topics.folders, Topics.items});
    return id;
  }

  @override
  Future<void> updateFolder(String id, {String? name, String? icon}) async {
    _requireUnlocked();
    if (id.isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '缺少 id');
    }
    await _repository.updateFolder(
      id,
      FoldersCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        icon: icon == null ? const Value.absent() : Value(icon),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    _notify({Topics.folders, Topics.items});
  }

  @override
  Future<void> removeFolder(String id) async {
    _requireUnlocked();
    await _repository.removeFolder(id);
    _notify({Topics.folders, Topics.items, Topics.item});
  }

  /// 清空整个保险库（设置页「删除所有数据」）。
  ///
  /// 与桌面同语义：**只删条目与文件夹，不动主密码**（用户还要继续用这个库）；
  /// 走一个事务，半途失败不会留下删了一半的库。
  @override
  Future<void> deleteAllData() async {
    _requireUnlocked();
    await _db.transaction(() async {
      for (final row in await _db.getAllEntries()) {
        await _db.deleteEntry(row.id);
      }
      for (final folder in await _db.getAllFolders()) {
        await _db.deleteFolder(folder.id);
      }
    });
    _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
  }

  // ─── 导出 / 导入 ───────────────────────────────────────

  @override
  Future<void> exportVault(String format, String path) async {
    _requireUnlocked();
    if (path.isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '缺少导出路径');
    }
    final String content;
    switch (format) {
      case 'encrypted':
        content = await _exporter.exportEncrypted();
      case 'bitwarden':
        content = await _exporter.exportBitwardenJson();
      case 'plain':
      default:
        content = await _exporter.exportPlainJson();
    }
    await _exporter.writeToFile(content, path);
  }

  @override
  Future<Map<String, dynamic>> importVault(String format, String path) async {
    _requireUnlocked();
    if (path.isEmpty) {
      throw VaultApiException(ErrorCodes.invalidRequest, '缺少导入路径');
    }
    final content = await _exporter.readFromFile(path);
    switch (format) {
      case 'bitwardenJson':
        final report = await _exporter.importBitwardenJson(content);
        _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
        return {
          'ok': true,
          'imported': report.entries,
          'folders': report.folders,
          'skipped': report.skipped.length,
          'skippedDetails': report.skipped,
          'extraUris': report.extraUris,
          'cardsAsNotes': report.cardsAsNotes,
        };
      case 'bitwardenCsv':
        final report = await _exporter.importBitwardenCsv(content);
        _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
        return {
          'ok': true,
          'imported': report.entries,
          'folders': report.folders,
          'skipped': report.skipped.length,
          'skippedDetails': report.skipped,
          'extraUris': report.extraUris,
          'cardsAsNotes': report.cardsAsNotes,
        };
      case 'easypass':
      default:
        final result = await _exporter.importFromJson(content);
        _notify({Topics.items, Topics.item, Topics.folders, Topics.search});
        return {
          'ok': true,
          'imported': result['entries'] ?? 0,
          'folders': result['folders'] ?? 0,
        };
    }
  }

  // ─── 智能体访问（移动端不提供）──────────────────────────
  //
  // 完整接口必须实现（UI 只有一份），但这里一律明确拒绝：手机版没有 MCP 端点、
  // 没有 DPAPI/Keystore 包裹材料，也没有「零介入」的会话域。设置页在移动端
  // 直接按 agentAccessState().enabled == false 隐藏入口。

  static Never _unsupported() => throw VaultApiException(
        ErrorCodes.unsupported,
        '本平台不提供智能体访问',
      );

  @override
  Future<bool> agentDomainUnlocked() async => false;

  @override
  Future<Map<String, dynamic>> agentAccessState() async =>
      const {'enabled': false, 'agentUnlocked': false};

  @override
  Future<void> enableAgentAccess() async => _unsupported();

  @override
  Future<void> disableAgentAccess() async => _unsupported();

  @override
  Future<void> resetAgentKey() async => _unsupported();

  @override
  Future<List<Map<String, dynamic>>> listAgentPairings() async => const [];

  @override
  Future<Map<String, dynamic>> createAgentPairing({
    required String nickname,
    required String mode,
    String? password,
  }) async =>
      _unsupported();

  @override
  Future<void> revokeAgentPairing(String id) async => _unsupported();

  @override
  Future<void> setAgentAccessMode({
    required String id,
    required String mode,
    String? password,
  }) async =>
      _unsupported();

  @override
  Future<void> unlockAgentDomain(String password) async => _unsupported();

  @override
  Future<void> lockAgentDomain() async => _unsupported();

  @override
  Stream<Map<String, dynamic>> get agentApprovalRequests =>
      const Stream<Map<String, dynamic>>.empty();

  @override
  Stream<Map<String, dynamic>> get agentApprovalResolved =>
      const Stream<Map<String, dynamic>>.empty();

  @override
  Future<bool> clearStandingRead(String pairingId) async => false;

  @override
  Future<bool> respondAgentApproval({
    required String approvalId,
    required bool allow,
    bool allowStandingRead = false,
  }) async =>
      false;

  @override
  Future<List<Map<String, dynamic>>> listAgentAudit({int limit = 100}) async =>
      const [];

  // ─── 变更通知 ──────────────────────────────────────────

  @override
  Stream<String> get changes => _changes.stream;

  // ─── 内部 ──────────────────────────────────────────────

  void _requireUnlocked() {
    if (!_session.isUnlocked) {
      throw VaultApiException(ErrorCodes.locked, ErrorMessages.locked);
    }
    _session.touch();
  }

  void _notify(Set<String> topics) {
    if (_changes.isClosed) return;
    for (final topic in topics) {
      _changes.add(topic);
    }
  }

  Future<void> _refreshAuthMaterial() async {
    try {
      _hasAuthMaterial = await _cryptoService.getStoredPasswordHash() != null;
    } catch (_) {
      _hasAuthMaterial = false;
    }
  }
}

/// 给 ExportImportService 的密钥读取器：未解锁时抛出（服务内部会转成空/错误）。
class _LockedKeyRequest implements Exception {
  const _LockedKeyRequest();
}
