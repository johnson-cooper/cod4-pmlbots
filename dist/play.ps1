<# Launches CoD4 (the CoD4x client) with the PMLBots mod and joins the local server. #>
param([int]$Port = 0)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-PmlConfig
if ($Port -eq 0) { $Port = $cfg.port }
if (Get-Process iw3mp -ErrorAction SilentlyContinue) { throw 'Call of Duty 4 is already running - close it first.' }
if (-not (Test-Path (Join-Path $cfg.gamePath 'Mods\pmlbots\mod.ff'))) { throw "Mods\pmlbots missing in $($cfg.gamePath). Re-run Install.bat." }
Start-Process (Join-Path $cfg.gamePath 'iw3mp.exe') -WorkingDirectory $cfg.gamePath -ArgumentList "+set fs_game mods/pmlbots +connect 127.0.0.1:$Port"
