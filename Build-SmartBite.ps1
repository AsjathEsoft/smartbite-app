# Run from the original SmartBite folder. Build a clean copy and keep local edits untouched.
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$api = 'https://smartbite-api-z484.onrender.com/api/v1'
$health = Invoke-RestMethod "$api/health" -TimeoutSec 180
if ($health.status -ne 'UP' -or $health.database -ne 'postgresql-connected') { throw 'SmartBite database is unavailable.' }
$apps = @{admin_app='Admin';customer_app='Customer';delivery_app='Delivery'}
foreach ($name in $apps.Keys) {
  if (!(Test-Path "$root\$name\android\key.properties")) { throw "Missing signing settings for $name" }
}
$out = Join-Path $root ('submission-' + (Get-Date -Format yyyyMMdd-HHmmss))
$source = Join-Path $env:TEMP ('SmartBite-' + [guid]::NewGuid())
git clone --depth 1 --branch main https://github.com/AsjathEsoft/smartbite-app.git $source
if ($LASTEXITCODE -ne 0) { throw 'GitHub clone failed.' }
New-Item -ItemType Directory $out | Out-Null
foreach ($name in $apps.Keys) {
  Push-Location "$source\$name"
  try {
    Copy-Item "$root\$name\android\key.properties" android\key.properties
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "Dependencies failed for $name" }
    flutter build apk --release "--dart-define=SMARTBITE_API_URL=$api"
    if ($LASTEXITCODE -ne 0) { throw "Release failed for $name" }
    Copy-Item build\app\outputs\flutter-apk\app-release.apk "$out\SmartBite-$($apps[$name]).apk"
  } finally {
    Remove-Item android\key.properties -ErrorAction SilentlyContinue
    Pop-Location
  }
}
Get-ChildItem "$out\*.apk" | Get-FileHash -Algorithm SHA256
Write-Host "APKs saved to $out"
