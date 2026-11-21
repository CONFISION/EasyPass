# 构建安卓包（本机环境适配版）
#
# 为什么需要这个脚本：
# 1) JDK：系统 JAVA_HOME 是 Oracle JDK 27，与 AGP 9.1.1 的搭配没测过；
#    统一钉死 Android Studio 自带的 JBR 21，少一个变量。
# 2) GRADLE_USER_HOME：系统的 scoop 那份里混着 9.3.1/9.7.1/9.8.0/9.8.1 多套缓存，
#    Kotlin DSL 脚本缓存跨版本互相污染，构建必报
#    `Unresolved reference 'run'/'file'/'plugins'`。本项目改用工作区内的
#    `.gradle_home`（专项专用，已 gitignore），不再往 ~ 里放东西。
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

# 2) GRADLE_USER_HOME：本项目专用目录，放在工作区内（已 gitignore）。
#    可用 EASYPASS_GRADLE_USER_HOME 覆盖（例如想把缓存放到别的盘）。
if ($env:EASYPASS_GRADLE_USER_HOME) {
    $env:GRADLE_USER_HOME = $env:EASYPASS_GRADLE_USER_HOME
} else {
    $env:GRADLE_USER_HOME = Join-Path $repo '.gradle_home'
}
New-Item -ItemType Directory -Force -Path $env:GRADLE_USER_HOME | Out-Null
Write-Host "GRADLE_USER_HOME -> $env:GRADLE_USER_HOME"

$argsList = @('build', 'apk')
if ($Release) { $argsList += '--release' } else { $argsList += '--debug' }
if ($SplitPerAbi) { $argsList += '--split-per-abi' }

Write-Host ("flutter " + ($argsList -join ' '))
& flutter @argsList
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$out = 'build\app\outputs\flutter-apk\'
Write-Host ''
Write-Host "产物目录：$out"
Get-ChildItem $out -Filter '*.apk' -ErrorAction SilentlyContinue | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize
