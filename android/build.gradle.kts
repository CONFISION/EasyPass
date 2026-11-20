allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// ─── 插件 compileSdk 兜底 ────────────────────────────────────────────────
// file_picker 8.3.7 在自己的 android/build.gradle 里写死了 compileSdk 34，而它的
// 传递依赖 flutter_plugin_android_lifecycle 要求「依赖方」compileSdk ≥ 36，
// AGP 的 checkDebugAarMetadata 会因此让整个构建失败。插件代码在 pub 缓存里，
// 不能改；这里在根工程统一把 Android library 子工程的 compileSdk 抬到 36。
//
// 用反射而不是直接引 AGP 类型：根工程没有 apply AGP，脚本编译期拿不到
// com.android.build.* 的类；反射对 AGP 8/9 的 setCompileSdk / setCompileSdkVersion
// 两种命名都兼容。只影响编译期 API 等级，不改运行时行为。
subprojects {
    // :app 已被上面的 evaluationDependsOn 提前求值，再注册 afterEvaluate 会直接抛错。
    if (name == "app") return@subprojects
    afterEvaluate {
        val androidExt = extensions.findByName("android") ?: return@afterEvaluate
        val cls = androidExt.javaClass
        val setters = listOf("setCompileSdk", "setCompileSdkVersion")
        for (name in setters) {
            val method = cls.methods.firstOrNull {
                it.name == name &&
                    it.parameterTypes.size == 1 &&
                    it.parameterTypes[0] == Int::class.javaPrimitiveType
            }
            if (method != null) {
                runCatching { method.invoke(androidExt, 36) }
                break
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
