$ErrorActionPreference = 'Stop'

# Builds one zip of the whole project on the Desktop, ready to copy to a Mac.
# It leaves out build folders, the git history, and files over 100 MB.

$root = 'C:\Users\2211n\Desktop\firebase'
$stage = Join-Path $env:TEMP 'csn_full'
$dest = Join-Path $stage 'CSN_app'

if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path $dest | Out-Null

robocopy $root $dest /E /NFL /NDL /NJH /NJS `
  /XD dist .git .cloud-attachments .freebuff build .dart_tool Pods .gradle .cxx .idea .symlinks `
  /XF *.apk *.aab *.zip | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed: $LASTEXITCODE" }

$stamp = Get-Date -Format 'yyyy-MM-dd'
$out = Join-Path ([Environment]::GetFolderPath('Desktop')) "CSN_app_full_$stamp.zip"
if (Test-Path $out) { Remove-Item $out -Force }
Compress-Archive -Path $dest -DestinationPath $out -CompressionLevel Optimal

Get-Item $out | Select-Object FullName, @{Name='SizeMB'; Expression={[math]::Round($_.Length/1MB,1)}} | Format-List
Write-Output 'Files in the zip:'
(Get-ChildItem $dest -Recurse -File).Count
Write-Output 'Guide files present:'
(Get-ChildItem $dest -Recurse -File -Include START_HERE.md, AI_SESSION_NOTES.md, RUN_ON_MAC.md, IOS_BUILD_HANDOFF.md, DEVICE_TEST_PLAN.md).Name

Remove-Item $stage -Recurse -Force
