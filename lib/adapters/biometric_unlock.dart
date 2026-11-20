// 命名参数映射到私有字段（与 local_vault_api.dart 同款）。
// ignore_for_file: prefer_initializing_formals

import 'dart:convert';
import 'dart:typed_data';

import 'package:local_auth/local_auth.dart';

import '../core/constants/app_constants.dart';
import '../core/storage/secret_store.dart';

/// 生物识别能力抽象：把 local_auth 的插件调用与业务代码隔开，测试可注入假实现。
abstract interface class BiometricAuthenticator {
  Future<bool> isAvailable();

  Future<bool> authenticate({required String reason});
}

/// 基于 local_auth 的真实实现。
///
/// local_auth 3.x 把旧版 `AuthenticationOptions` 拆成了方法参数：
/// `biometricOnly: true` 对应"只允许生物识别（不走 PIN/图案）"，
/// `persistAcrossBackgrounding: true` 对应旧版的 `stickyAuth`。
class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  LocalAuthBiometricAuthenticator([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.canCheckBiometrics) return false;
      return await _auth.isDeviceSupported();
    } catch (_) {
      // 设备没有传感器、系统服务异常等：对调用方统一按"不可用"处理。
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      // 取消、锁定、没有可用生物识别等都以 false 返回，不把异常抛给 UI。
      return false;
    }
  }
}

/// 生物识别解锁凭据存储。
///
/// **安全边界：这是「系统钥匙串 + 生物识别门禁」，不是硬件绑定的 CryptoObject。**
/// vaultKey 以 base64 存进 flutter_secure_storage（Android 上是 Keystore 保护的
/// EncryptedSharedPreferences），每次读取前必须通过 BiometricPrompt；但
/// BiometricPrompt 只负责"谁来读"，不负责"只有它能解密"。拿到同一 App 沙箱
/// 代码执行能力的人仍可绕过 UI 直接读 keystore 密文 —— 与桌面版「同一 OS 用户
/// 是边界」的威胁模型一致，属于产品接受的边界。
class BiometricUnlockStore {
  BiometricUnlockStore({
    required SecretStore secretStore,
    required BiometricAuthenticator authenticator,
  })  : _secretStore = secretStore,
        _authenticator = authenticator;

  /// 生物识别凭据在 SecretStore 中的键名。
  static const String storageKey = 'ep.biometric.vault.key.v1';

  final SecretStore _secretStore;
  final BiometricAuthenticator _authenticator;

  /// 是否已经存入 vaultKey（不代表设备当前一定可认证）。
  Future<bool> get isEnrolled async {
    final stored = await _secretStore.read(key: storageKey);
    return stored != null;
  }

  /// 当前设备是否可以走生物识别。
  Future<bool> get isAvailable => _authenticator.isAvailable();

  /// 认证通过后把 vaultKey 写入 SecretStore；认证失败/写入失败返回 false。
  Future<bool> enroll(
    Uint8List vaultKey, {
    String reason = '启用生物识别解锁',
  }) async {
    // 先复制：BiometricPrompt 可能让 App 进入 paused，VaultLifecycleLock 会
    // 立即锁会话并原地清零原 buffer；这里必须只操作自己的副本。
    final keyBytes = Uint8List.fromList(vaultKey);
    try {
      if (!await _authenticator.authenticate(reason: reason)) return false;
      await _secretStore.write(key: storageKey, value: base64Encode(keyBytes));
      return true;
    } catch (_) {
      // 存储写入失败同样按未启用处理，避免 UI 显示"已开启"但实际没有凭据。
      return false;
    } finally {
      keyBytes.fillRange(0, keyBytes.length, 0);
    }
  }

  /// 认证通过后读出 vaultKey；未录入、解码失败、长度不对都返回 null。
  Future<Uint8List?> unlock({String reason = '解锁 EasyPass'}) async {
    if (!await _authenticator.authenticate(reason: reason)) return null;
    final stored = await _secretStore.read(key: storageKey);
    if (stored == null || stored.isEmpty) return null;

    Uint8List? decoded;
    try {
      decoded = base64Decode(stored);
      if (decoded.length != AppConstants.pbkdf2KeyLength) return null;
      // 返回副本：中间解码 buffer 必须在 finally 里清零。
      return Uint8List.fromList(decoded);
    } on FormatException {
      return null;
    } finally {
      // Dart 的 GC 不保证及时回收，能清就清；这是尽力而为的缓解措施。
      decoded?.fillRange(0, decoded.length, 0);
    }
  }

  /// 删除生物识别凭据。
  Future<void> disable() => _secretStore.delete(key: storageKey);
}
