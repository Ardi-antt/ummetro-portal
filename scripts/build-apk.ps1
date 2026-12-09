$ErrorActionPreference = 'Stop'

$env:JAVA_HOME = 'D:\Dev\jdk-21'
$env:ANDROID_SDK_ROOT = 'D:\Dev\android-sdk'
$env:ANDROID_HOME = 'D:\Dev\android-sdk'
$env:PUB_CACHE = 'D:\Dev\pub-cache'
$env:GRADLE_USER_HOME = 'D:\Dev\gradle'
$env:TEMP = 'D:\Dev\temp'
$env:TMP = 'D:\Dev\temp'
$env:PATH = "D:\Dev\flutter\bin;D:\Dev\jdk-21\bin;D:\Dev\android-sdk\cmdline-tools\latest\bin;D:\Dev\android-sdk\platform-tools;$env:PATH"

$repoRoot = Split-Path -Parent $PSScriptRoot
$buildPath = $repoRoot

# gradlew.bat on Windows splits paths containing '&' unless run via a clean junction path.
if ($repoRoot -match '[& ]') {
  $linkPath = 'D:\Dev\ummetro_build'
  if (-not (Test-Path $linkPath)) {
    New-Item -ItemType Junction -Path $linkPath -Target $repoRoot | Out-Null
  }
  $buildPath = $linkPath
}

Set-Location $buildPath

Write-Host "Running flutter pub get..."
flutter pub get

Write-Host "Building release APK..."
flutter build apk --release

$apkPath = Join-Path $repoRoot "build\app\outputs\flutter-apk\app-release.apk"
if (Test-Path $apkPath) {
  $sizeMb = [math]::Round((Get-Item $apkPath).Length / 1MB, 2)
  Write-Host "APK berhasil dibuat: $apkPath ($sizeMb MB)" -ForegroundColor Green
}
