$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$artifactRoot = Join-Path $projectRoot 'artifacts'
$stage = Join-Path $artifactRoot 'csn_live_release_bundle'
$zipPath = Join-Path $artifactRoot 'csn_live_submission_package.zip'
$apkPath = Join-Path $artifactRoot 'csn_live_arm64_review.apk'

if (-not (Test-Path -LiteralPath $apkPath)) {
  throw 'Build and copy the Android ARM64 review APK into artifacts before packaging.'
}
if (Test-Path -LiteralPath $stage) {
  $resolvedStage = (Resolve-Path -LiteralPath $stage).Path
  if (-not $resolvedStage.StartsWith($artifactRoot, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Refusing to clear a package folder outside this project artifacts directory.'
  }
  Remove-Item -LiteralPath $resolvedStage -Recurse -Force
}
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }

New-Item -ItemType Directory -Path $stage -Force | Out-Null
$files = @(
  'README.md', 'FIREBASE_SETUP.md', 'THIRD_PARTY_NOTICES.md', 'firebase.json', '.firebaserc.example',
  '.gitignore', '.metadata', 'analysis_options.yaml', 'pubspec.yaml', 'pubspec.lock'
)
foreach ($file in $files) {
  Copy-Item -LiteralPath (Join-Path $projectRoot $file) -Destination $stage
}
foreach ($directory in @('android', 'ios', 'lib', 'assets', 'firebase', 'scripts', 'docs')) {
  Copy-Item -LiteralPath (Join-Path $projectRoot $directory) -Destination $stage -Recurse
}

$generatedDirectories = @(
  (Join-Path $stage 'android\.gradle'),
  (Join-Path $stage 'android\build'),
  (Join-Path $stage 'android\app\build'),
  (Join-Path $stage 'ios\Pods'),
  (Join-Path $stage 'ios\.symlinks'),
  (Join-Path $stage 'ios\build'),
  (Join-Path $stage 'ios\Flutter\ephemeral'),
  (Join-Path $stage 'scripts\node_modules')
)
foreach ($path in $generatedDirectories) {
  if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
}
foreach ($path in @(
  (Join-Path $stage 'android\local.properties'),
  (Join-Path $stage 'android\key.properties'),
  (Join-Path $stage 'ios\Flutter\Generated.xcconfig')
)) {
  if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
}

$reviewFolder = Join-Path $stage 'review_build'
New-Item -ItemType Directory -Path $reviewFolder -Force | Out-Null
Copy-Item -LiteralPath $apkPath -Destination (Join-Path $reviewFolder 'csn_live_arm64_review.apk')

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archiveFile = [System.IO.File]::Open($zipPath, [System.IO.FileMode]::CreateNew)
$archive = [System.IO.Compression.ZipArchive]::new(
  $archiveFile,
  [System.IO.Compression.ZipArchiveMode]::Create,
  $false
)
try {
  foreach ($item in Get-ChildItem -LiteralPath $stage -File -Recurse -Force) {
    $relative = $item.FullName.Substring($stage.TrimEnd('\').Length + 1).Replace('\', '/')
    $entry = $archive.CreateEntry($relative, [System.IO.Compression.CompressionLevel]::Optimal)
    $input = [System.IO.File]::OpenRead($item.FullName)
    $output = $entry.Open()
    try { $input.CopyTo($output) }
    finally { $output.Dispose(); $input.Dispose() }
  }
} finally {
  $archive.Dispose()
  $archiveFile.Dispose()
}
Get-FileHash -LiteralPath $zipPath -Algorithm SHA256 | Format-List
Get-Item -LiteralPath $zipPath | Select-Object FullName, Length
