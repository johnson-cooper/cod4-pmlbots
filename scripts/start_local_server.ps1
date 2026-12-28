<# Starts the isolated CoD4x dedicated server on loopback only. Usage: start_local_server.ps1 -Mod mods/mp_bots [-Port 28960] [-Extra '+set x y'] #>
param([string]$Mod='mods/mp_bots',[int]$Port=28961,[string]$Extra='',[string]$Map='mp_backlot',[string]$Gametype='sd',[int]$Dedicated=1)
$run=if($env:PMLBOTS_RUN){$env:PMLBOTS_RUN}elseif(Test-Path 'C:\pmlbots_server\run'){'C:\pmlbots_server\run'}else{Join-Path $PSScriptRoot '..\server\run' | Resolve-Path}
if(Get-NetUDPEndpoint -LocalPort $Port -ea 0){throw "UDP $Port already in use"}
$args="+set dedicated $Dedicated +set net_ip 127.0.0.1 +set net_port $Port +set sv_authorizemode -1 +set sv_noauth 1 +set rcon_password localtest +set logfile 2 +set g_log games_mp.log +set g_logsync 1 +set fs_game $Mod +set g_gametype $Gametype +map $Map $Extra"
$p=Start-Process (Join-Path $run 'cod4x18_dedrun.exe') -ArgumentList $args -WorkingDirectory $run -PassThru -WindowStyle Hidden
"PID $($p.Id)"; $p.Id | Set-Content (Join-Path $run 'server.pid')

