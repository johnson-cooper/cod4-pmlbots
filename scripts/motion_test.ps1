<# Runs one map on an isolated local server with movement telemetry, then analyses it for stuck/loop/spin bots.
   motion_test.ps1 -Map mp_crash -Port 28981 -Minutes 12 [-Preset veteran] [-NoAnalyze]
   Several maps can run at once: each gets its own instance folder server/inst/<map> (junctions to the shared
   game files, private copy of mods/pmlbots) so the logs never mix. Promod forces g_log to games_mp.log, so the log
   to read is  server/inst/<map>/mods/pmlbots/games_mp.log.
   Only ever stops the process it started. #>
param([Parameter(Mandatory)][string]$Map, [int]$Port = 28981, [double]$Minutes = 10, [string]$Preset = 'veteran',
      [switch]$NoAnalyze, [int]$Fill = 10, [string]$Extra = '')
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$src = Join-Path $root 'server\run'
$inst = Join-Path $root "server\inst\$Map"
New-Item -ItemType Directory -Force $inst | Out-Null
foreach ($d in 'main', 'zone', 'usermaps') {
    $p = Join-Path $inst $d
    if (-not (Test-Path $p)) { New-Item -ItemType Junction -Path $p -Target (Join-Path $src $d) | Out-Null }
}
foreach ($f in 'cod4x18_dedrun.exe', 'globalconfig.cfg') { Copy-Item (Join-Path $src $f) (Join-Path $inst $f) -Force }
$mod = Join-Path $inst 'mods\pmlbots'
New-Item -ItemType Directory -Force $mod | Out-Null
robocopy (Join-Path $src 'mods\pmlbots') $mod /MIR /XF *.log /NFL /NDL /NJH /NJS /np | Out-Null
Remove-Item (Join-Path $mod '*.log') -ErrorAction SilentlyContinue
$logf = Join-Path $mod 'games_mp.log'

$sets = [ordered]@{
    dedicated = 1; net_ip = '127.0.0.1'; net_port = $Port; sv_authorizemode = -1; sv_noauth = 1
    rcon_password = 'rottest123'; logfile = 2; g_log = 'games_mp.log'; g_logsync = 1
    fs_game = 'mods/pmlbots'; g_gametype = 'sd'; promod_mode = 'custom_public_lan'
    sv_hostname = "motion $Map"; sv_maxclients = 24
    bots_main_firstIsHost = 0; bots_manage_fill = $Fill; bots_manage_fill_mode = 0
    bots_manage_fill_kick = 1; bots_manage_fill_spec = 1; bots_team = 'autoassign'; bots_team_force = 1
    pml_class_rotate = 2; pml_reserve_for_humans = 0; pml_telemetry = 1
    sv_maprotation = "gametype sd map $Map"
}
$pre = Join-Path $root "dist\presets\$Preset.cfg"
Get-Content $pre | ForEach-Object { if ($_ -match '^\s*set\s+(\S+)\s+(.+?)\s*$') { $sets[$Matches[1]] = $Matches[2].Trim('"') } }
$argList = ($sets.GetEnumerator() | ForEach-Object { '+set {0} "{1}"' -f $_.Key, $_.Value }) -join ' '
$argList += " $Extra +map $Map"
$p = Start-Process -FilePath (Join-Path $inst 'cod4x18_dedrun.exe') -WorkingDirectory $inst -ArgumentList $argList -WindowStyle Minimized -PassThru
"started $Map pid $($p.Id) port $Port for $Minutes min -> $logf"
Start-Sleep -Seconds ([int]($Minutes * 60))
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
Start-Sleep 2
if (-not $NoAnalyze) {
    "=== $Map ==="
    python (Join-Path $root 'scripts\analyze_motion.py') $logf
}
