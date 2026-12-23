$ErrorActionPreference = 'Stop'
$root = 'C:\Users\2211n\Desktop\firebase'
$stage = Join-Path $env:TEMP 'csn_pkg'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path $stage | Out-Null
$dest = Join-Path $stage 'csn_live'

robocopy (Join-Path $root 'csn_live') $dest /E /NFL /NDL /NJH /NJS /XD build .dart_tool Pods .gradle .cxx .idea .symlinks /XF *.apk | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed: $LASTEXITCODE" }

$out = Join-Path $root 'dist\csn_live_submission_package_fixed.zip'
if (Test-Path $out) { Remove-Item $out -Force }
Compress-Archive -Path $dest -DestinationPath $out -CompressionLevel Optimal

# The Mac/iOS zip holds the same source; keep both copies in step.
$iosOut = Join-Path $root 'dist\csn_live_ios_project.zip'
if (Test-Path $iosOut) { Remove-Item $iosOut -Force }
Copy-Item $out $iosOut

Get-Item $out, $iosOut | Select-Object FullName, Length | Format-List
Write-Output 'Contains docs/RUN_ON_MAC.md: '
(Get-ChildItem (Join-Path $dest 'docs') -Filter RUN_ON_MAC.md).Name -ne $null
Remove-Item $stage -Recurse -Force
