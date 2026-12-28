<# Builds build\release\PMLBots-<version>-windows.zip from this repo (no Promod/CoD4x binaries are included - the installer
   downloads them with checksum verification). Usage: powershell -File tools\make_release.ps1 #>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$ver = (Get-Content "$root\VERSION" -Raw).Trim()
$out = "$root\build\release"; $stage = "$out\PMLBots"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force "$stage\pmlbots" | Out-Null
foreach ($d in 'maps', 'scripts', 'scriptdata') { Copy-Item "$root\src\bw\$d" "$stage\pmlbots" -Recurse -Force }
Copy-Item "$root\src\overlay\*" "$stage\pmlbots" -Recurse -Force
Copy-Item "$root\dist\*" $stage -Recurse -Force
Copy-Item "$root\README.md", "$root\LICENSE.md", "$root\NOTICE.md", "$root\VERSION" $stage -Force
$zip = "$out\PMLBots-$ver-windows.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, 'Optimal', $true)
"{0}  {1:N1} MB" -f $zip, ((Get-Item $zip).Length / 1MB)
(Get-FileHash $zip -Algorithm SHA256).Hash + "  " + (Split-Path $zip -Leaf)
