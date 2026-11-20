import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 发布签名材料放在 android/key.properties（已被 android/.gitignore 忽略）。
// 缺失时 release 回退 debug 签名，保证本地 `flutter run --release` 仍可用；
// 正式发布前必须补齐该文件，debug 签名的包不可上架。
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

// 本次构建是否真的在出 release 包：buildTypes.release 的配置在 debug 构建时也会
// 被执行，所以"缺 key.properties 就报错"必须只在 release 任务上触发，否则本地
// debug 构建会被拖死。
val isReleaseBuild = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}

// 显式逃生门：允许本地打一个 debug 签名的 release 包（仅用于自测，禁止分发）。
val allowDebugSigning =
    (project.findProperty("allowDebugSigning") as String?)?.toBoolean() ?: false

android {
    namespace = "com.easypass.app"
    // file_picker 的传递依赖 flutter_plugin_android_lifecycle 要求依赖它的工程
    // 至少 compileSdk 36（AAR metadata 检查）；Flutter 模板默认值比它低，必须抬到 36。
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 包名一经发布就不要改：改了等于换一个应用（升级装不上、数据搬不过去）。
        applicationId = "com.easypass.app"
        // flutter_secure_storage 的下限是 23；Flutter 默认值通常更高，取两者较大的。
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-apk-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // 只有 key.properties 存在时才创建 release 签名配置：否则 AGP 在配置阶段
        // 就会因为缺少 storeFile / 密码而失败，本地 debug 构建也会被拖下水。
        if (hasKeystoreProperties) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // 有正式签名就用正式签名。缺 key.properties 时**默认 fail fast**：
            // 静默回退 debug 签名会让发布流水线把"debug 证书测试包"当正式产物发出去。
            // 本地自测确实需要时显式加 -PallowDebugSigning=true。
            if (hasKeystoreProperties) {
                signingConfig = signingConfigs.getByName("release")
            } else if (allowDebugSigning || !isReleaseBuild) {
                println("WARNING: android/key.properties not found; this build uses debug signing (local only).")
                signingConfig = signingConfigs.getByName("debug")
            } else {
                throw GradleException(
                    "android/key.properties 缺失：release 构建必须使用正式签名。" +
                        "请按 docs/android-signing.md 配置；" +
                        "确实要打 debug 签名的测试包请加 -PallowDebugSigning=true。"
                )
            }
        }
    }
}

dependencies {
    // local_auth 的 BiometricPrompt 需要宿主主题是 Theme.AppCompat（见 styles.xml）；
    // 这个依赖只提供主题与兼容类，不引入新的运行时服务。
    implementation("androidx.appcompat:appcompat:1.7.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
