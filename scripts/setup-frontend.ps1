<#
 One-time setup for the Flutter app.
 The repo contains only our Dart code (lib/, test/, pubspec.yaml). This script generates the
 platform folders (android/, web/) with `flutter create`, patches the Android manifest so the
 app may use the network, and installs packages.
 Run from the repo root:  .\scripts\setup-frontend.ps1
#>
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root "frontend")

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "Flutter is not on your PATH. Install it from https://docs.flutter.dev/get-started/install/windows and reopen PowerShell."
}

if (-not (Test-Path "android") -or -not (Test-Path "web")) {
    $tmp = Join-Path $env:TEMP "careeriq_scaffold"
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    flutter create --platforms=web,android --org com.careeriq --project-name careeriq $tmp
    foreach ($dir in "android", "web") {
        if (-not (Test-Path $dir)) { Copy-Item (Join-Path $tmp $dir) $dir -Recurse }
    }
    if (-not (Test-Path ".metadata")) { Copy-Item (Join-Path $tmp ".metadata") "." -ErrorAction SilentlyContinue }
    Remove-Item $tmp -Recurse -Force
}

# Allow internet access, and plain-http to the local dev server (debug use only).
$manifest = "android\app\src\main\AndroidManifest.xml"
$text = Get-Content $manifest -Raw
if ($text -notmatch "android.permission.INTERNET") {
    $text = $text -replace "<application", "<uses-permission android:name=`"android.permission.INTERNET`"/>`n    <application"
}
if ($text -notmatch "usesCleartextTraffic") {
    $text = $text -replace "<application", "<application android:usesCleartextTraffic=`"true`""
}
Set-Content $manifest $text -NoNewline

flutter pub get
Write-Host "Frontend ready." -ForegroundColor Green
