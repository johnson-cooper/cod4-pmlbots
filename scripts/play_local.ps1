<# Launches the CoD4x client with the pmlbots mod loaded and joins the local practice server.
   Usage: play_local.ps1 [-Game 'C:\Games\steamapps\common\Call of Duty 4'] [-Port 28961] #>
param([string]$Game='C:\Games\steamapps\common\Call of Duty 4',[int]$Port=28961)
if(-not (Test-Path "$Game\Mods\pmlbots\mod.ff")){ throw "Mods\pmlbots not found in $Game" }
if(Get-Process iw3mp -ea 0){ throw 'Game already running - close it first' }
Start-Process "$Game\iw3mp.exe" -WorkingDirectory $Game -ArgumentList "+set fs_game mods/pmlbots +connect 127.0.0.1:$Port"
