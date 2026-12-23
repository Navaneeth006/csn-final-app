$ErrorActionPreference = 'Stop'

$required = @(
  'CSN_FB_API_KEY',
  'CSN_FB_SENDER_ID',
  'CSN_FB_PROJECT_ID',
  'CSN_FB_STORAGE_BUCKET',
  'CSN_FB_ANDROID_APP_ID'
)
foreach ($name in $required) {
  if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) {
    throw "Set $name from the owner's Firebase project before making a store build."
  }
}

$signingPath = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')) 'android\key.properties'
if (-not (Test-Path -LiteralPath $signingPath)) {
  throw 'Create android/key.properties from android/key.properties.example with the owners private upload key details.'
}
$signingText = Get-Content -LiteralPath $signingPath -Raw
foreach ($name in @('storeFile', 'storePassword', 'keyAlias', 'keyPassword')) {
  if ($signingText -notmatch "(?m)^$name=.+$") {
    throw "Add the real $name to the private android/key.properties file before building."
  }
}

Push-Location (Join-Path $PSScriptRoot '..')
try {
  flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'Dependency setup failed.' }
  flutter analyze --no-pub
  if ($LASTEXITCODE -ne 0) { throw 'Static analysis failed.' }
  flutter build appbundle --release --build-name=1.0.0 --build-number=1 `
    "--dart-define=CSN_FB_API_KEY=$env:CSN_FB_API_KEY" `
    "--dart-define=CSN_FB_SENDER_ID=$env:CSN_FB_SENDER_ID" `
    "--dart-define=CSN_FB_PROJECT_ID=$env:CSN_FB_PROJECT_ID" `
    "--dart-define=CSN_FB_STORAGE_BUCKET=$env:CSN_FB_STORAGE_BUCKET" `
    "--dart-define=CSN_FB_ANDROID_APP_ID=$env:CSN_FB_ANDROID_APP_ID"
  if ($LASTEXITCODE -ne 0) { throw 'Android App Bundle build failed.' }
} finally {
  Pop-Location
}
