<# Removes what Install.bat created: the server folder, downloads, config, and the Mods\pmlbots folder in your game
   (only if it holds just the three Promod files). Your game files are never modified, so nothing else needs undoing. #>
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-PmlConfig
if (Test-PmlServerRunning) { Get-Process cod4x18_dedrun | Stop-Process -Force }
$ans = Read-Host "Delete $($cfg.serverDir), downloads and $($cfg.gamePath)\Mods\pmlbots ? (y/N)"
if ($ans -ne 'y') { return }
$cm = Join-Path $cfg.gamePath 'Mods\pmlbots'
if (Test-Path $cm) {
    $extra = Get-ChildItem $cm -File | Where-Object { $_.Name -notin 'mod.ff', 'pml220.iwd', 'z_c_r.iwd' }
    if ($extra) { Write-Warning "Mods\pmlbots has other files; leaving it in place." } else { Remove-Item $cm -Recurse -Force }
}
Remove-Item $cfg.serverDir -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $PSScriptRoot 'downloads') -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $PSScriptRoot\config.json -Force -ErrorAction SilentlyContinue
Write-Host 'Removed. You can delete this folder too.'
