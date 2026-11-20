import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../adapters/local_vault_api.dart';
import '../../../client/api_providers.dart';

/// 生物识别解锁的 UI 控制器：把 [LocalVaultApi] 的生物识别接口暴露给锁屏/设置页。
///
/// 桌面端没有 [LocalVaultApi]（核心进程持有保险库），provider 返回 null，
/// 锁屏按钮和设置开关因此完全不渲染；移动端才有本地单进程 API。
class BiometricUnlockController {
  BiometricUnlockController(this._api);

  final LocalVaultApi _api;

  Future<bool> get isAvailable => _api.biometricAvailable;
  Future<bool> get isEnrolled => _api.biometricEnrolled;
  Future<bool> enable() => _api.enableBiometricUnlock();
  Future<void> disable() => _api.disableBiometricUnlock();
  Future<bool> unlock() => _api.unlockWithBiometric();
}

final biometricUnlockProvider = Provider<BiometricUnlockController?>((ref) {
  final api = ref.watch(vaultApiProvider);
  return api is LocalVaultApi ? BiometricUnlockController(api) : null;
});
