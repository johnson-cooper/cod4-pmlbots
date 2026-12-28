<# Starts the local PMLBots practice server (loopback only, 127.0.0.1) with bots filling the server to 10 players.
   Start-Server.bat [-Preset veteran] [-Map mp_backlot] [-Rotation] [-Port 28961] [-Players 10]
   -Rotation cycles the six Promod maps (mp_backlot, mp_crash, mp_crossfire, mp_citystreets, mp_strike, mp_vacant). #>
param([string]$Preset = 'veteran', [string]$Map = 'mp_backlot', [switch]$Rotation, [int]$Port = 0, [int]$Players = 10)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-PmlConfig
if ($Port -eq 0) { $Port = $cfg.port }
if (Test-PmlServerRunning) { throw 'A CoD4x server is already running. Close it first (or use Stop-Server.bat).' }
$run = $cfg.serverDir
$sets = [ordered]@{
    dedicated = 1; net_ip = '127.0.0.1'; net_port = $Port; sv_authorizemode = -1; sv_noauth = 1
    rcon_password = $cfg.rconPassword; logfile = 2; g_log = 'games_mp.log'; g_logsync = 1
    fs_game = 'mods/pmlbots'; g_gametype = 'sd'; promod_mode = 'custom_public_lan'
    sv_hostname = 'PMLBots practice'; sv_maxclients = 24
    bots_main_firstIsHost = 0; bots_manage_fill = $Players; bots_manage_fill_mode = 0
    bots_manage_fill_kick = 1; bots_manage_fill_spec = 1; bots_team = 'autoassign'; bots_team_force = 1
    pml_class_rotate = 2; pml_reserve_for_humans = 1
}
foreach ($kv in (Get-Preset $Preset)) { $sets[$kv[0]] = $kv[1] }
if ($Rotation) {
    $pool = 'mp_backlot', 'mp_crash', 'mp_crossfire', 'mp_citystreets', 'mp_strike', 'mp_vacant'
    $sets['sv_maprotation'] = ($pool | ForEach-Object { "gametype sd map $_" }) -join ' '
    # The engine keeps a "maps still to play" list. Starting with +map leaves it empty, so at match end it would restart from the
    # first entry (replaying mp_backlot). Seed it with the maps AFTER the starting map so the first rotation goes to the next one.
    $i = [Array]::IndexOf($pool, $Map)
    if ($i -ge 0) { $rest = $pool[($i + 1)..($pool.Count - 1)] + $pool[0..($i - 1)] ; if ($i -eq 0) { $rest = $pool[1..($pool.Count - 1)] }; if ($i -eq ($pool.Count - 1)) { $rest = $pool[0..($pool.Count - 2)] } }
    else { $rest = $pool }
    $sets['sv_maprotationcurrent'] = ($rest | ForEach-Object { "gametype sd map $_" }) -join ' '
}
$argList = ($sets.GetEnumerator() | ForEach-Object { '+set {0} "{1}"' -f $_.Key, $_.Value }) -join ' '
$argList += " +map $Map"
Start-Process -FilePath (Join-Path $run 'cod4x18_dedrun.exe') -WorkingDirectory $run -ArgumentList $argList -WindowStyle Minimized
Write-Host "Server starting: preset '$Preset', map $Map, port $Port, $Players players (bots fill the rest)."
Write-Host "Give it ~20-40 seconds, then run Play.bat (or in the game console: connect 127.0.0.1:$Port)."
