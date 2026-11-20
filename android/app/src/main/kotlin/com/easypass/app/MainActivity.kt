package com.easypass.app

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * FlutterFragmentActivity（而不是 FlutterActivity）是有意的：
 * 手机端后续要用 BiometricPrompt 做生物识别解锁，它要求宿主是 FragmentActivity。
 */
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // 密码管理器界面（主密码、条目明文）禁止截屏与最近任务缩略图：
        // FLAG_SECURE 让系统在截图/录屏时返回黑屏，并从 Recents 快照中抹掉内容。
        // 必须在任何 setContentView 之前设置，否则首帧可能已经进入了快照。
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 单进程模式没有核心进程，也没有 path_provider：数据目录由原生侧给出。
        // 用 noBackupFilesDir 而不是 filesDir —— 密码库不参与系统自动备份，
        // 避免密文随云备份离开设备。
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.easypass.app/paths",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDataDirectory" ->
                    result.success(applicationContext.noBackupFilesDir.absolutePath)
                else -> result.notImplemented()
            }
        }
    }
}
