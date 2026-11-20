# 构建安卓包（本机环境适配版）
#
# 为什么需要这个脚本：
# 1) 系统 JAVA_HOME 是 Oracle JDK 27，Gradle 9.3.1 内嵌的 Kotlin 2.2 编译 Kotlin DSL
#    脚本时会报一堆莫名其妙的 "Unresolved reference 'run'/'file'/'plugins'"。
#    必须换成 Android Studio 自带的 JBR 21。
# 2) 本机 scoop 的 GRADLE_USER_HOME 里那份 gradle-9.3.1 发行包解压不完整（最小 Kotlin DSL
#    工程都会 NoSuchMethodError），换一个干净的 GRADLE_USER_HOME 即可。
#
# 用法：
#   .\tool\build_android.ps1                # debug APK（默认）
#   .\tool\build_android.ps1 -Release       # release APK（需要 android/key.properties）
#   .\tool\build_android.ps1 -SplitPerAbi   # 按 ABI 拆分（体积更小）
param(
    [switch]$Release,
    [switch]$SplitPerAbi
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

# 1) JDK：优先 Android Studio 自带 JBR 21
$jbr = 'C:\Program Files\Android\Android Studio\jbr'
if (Test-Path $jbr) {
    $env:JAVA_HOME = $jbr
    Write-Host "JAVA_HOME -> $jbr"
} else {
    Write-Warning '未找到 Android Studio JBR，沿用当前 JAVA_HOME（需为 JDK 17-21）'
}

# 2) GRADLE_USER_HOME：默认用干净的 ~/.gradle_easypass（scoop 那份发行包已损坏）
if (-not $env:EASYPASS_GRADLE_USER_HOME) {
    $env:GRADLE_USER_HOME = Join-Path $env:USERPROFILE '.gradle_easypass'
} else {
    $env:GRADLE_USER_HOME = $env:EASYPASS_GRADLE_USER_HOME
}
New-Item -ItemType Directory -Force -Path $env:GRADLE_USER_HOME | Out-Null
Write-Host "GRADLE_USER_HOME -> $env:GRADLE_USER_HOME"

$argsList = @('build', 'apk')
if ($Release) { $argsList += '--release' } else { $argsList += '--debug' }
if ($SplitPerAbi) { $argsList += '--split-per-abi' }

Write-Host ("flutter " + ($argsList -join ' '))
& flutter @argsList
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$out = if ($Release) { 'build\app\outputs\flutter-apk\' } else { 'build\app\outputs\flutter-apk\' }
Write-Host ''
Write-Host "产物目录：$out"
Get-ChildItem $out -Filter '*.apk' -ErrorAction SilentlyContinue | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize