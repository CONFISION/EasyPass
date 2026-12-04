# EasyPass 3.2.0

## 新增

- **Android 手机端**：同一个保险库装进手机。单进程运行——没有核心服务、没有回环 socket、不需要 INTERNET 权限；数据库在 App 私有 `noBackupFilesDir`，不进任何云备份。窄屏走底部导航 + 长按 / ⋮ 条目菜单，宽屏仍是桌面两栏。
- **Android 生物识别解锁**：设置里开一次，之后打开应用直接弹系统指纹 / 面容，主密码退为第二选择；vaultKey 存在系统钥匙串（Keystore 保护）里，BiometricPrompt 通过后才读。改主密码自动失效旧凭据。
- **Android APK 随 Release 发布**：本版起 Release 页面同时提供 `EasyPass-3.2.0-android-arm64.apk`（正式证书签名，仅 arm64）。

## 说明

- Android 目前没有应用商店版本，APK 侧载安装（`adb install -r` 或直接点开安装）。
- **仅 arm64**：2017 年以后的 Android 手机基本都是 arm64。32 位老机型（armeabi-v7a）本版不提供。
- Windows 侧与 3.1.0 功能一致，本版没有行为变更。

## 修复

- 无（本版只新增 Android 端与对应发布流程）。