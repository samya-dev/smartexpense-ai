$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Frontend = Join-Path $Root "frontend"
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw "Flutter was not found. Install Flutter and add flutter/bin to PATH first."
}
Set-Location $Frontend
if (-not (Test-Path "android") -or -not (Test-Path "ios")) {
  # Protect the hand-written app source from any files a Flutter template may regenerate.
  $Backup = Join-Path ([System.IO.Path]::GetTempPath()) ("smartexpense_flutter_backup_" + [guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Path $Backup | Out-Null
  $Preserve = @("lib", "test", "assets", "pubspec.yaml", "analysis_options.yaml", "README.md")
  foreach ($Item in $Preserve) {
    if (Test-Path $Item) { Copy-Item $Item (Join-Path $Backup $Item) -Recurse -Force }
  }
  try {
    flutter create --platforms=android,ios --org com.smartlab --project-name smartexpense_ai --no-pub .
  }
  finally {
    foreach ($Item in $Preserve) {
      if (Test-Path $Item) { Remove-Item $Item -Recurse -Force }
      if (Test-Path (Join-Path $Backup $Item)) { Copy-Item (Join-Path $Backup $Item) $Item -Recurse -Force }
    }
    Remove-Item $Backup -Recurse -Force -ErrorAction SilentlyContinue
  }
}
python (Join-Path $Root "scripts/patch_mobile_platforms.py")
flutter pub get
Write-Host "Bootstrap complete. Start an Android emulator, then run: cd frontend; flutter run" -ForegroundColor Green
