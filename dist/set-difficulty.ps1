<# Changes bot difficulty on the RUNNING server (no restart; bots update within ~5 seconds).
   Set-Difficulty.bat                      -> pick from a menu
   Set-Difficulty.bat elite                -> both teams Elite   (rookie | club | scrim | veteran | elite | mixed)
   Set-Difficulty.bat veteran -Allies elite -Axis rookie   -> different level per team (handicap matches)
   Presets live in the presets\ folder as plain text; copy one to make your own. #>
param([string]$Preset, [string]$Allies, [string]$Axis, [int]$Port = 0)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-PmlConfig
if ($Port -eq 0) { $Port = $cfg.port }
if (-not (Test-PmlServerRunning)) { throw 'The server is not running. Start it with Start-Server.bat first (or pass -Preset to Start-Server.bat).' }

function LevelOf([string]$n) { foreach ($kv in (Get-Preset $n)) { if ($kv[0] -eq 'pml_difficulty') { return $kv[1] } } }

if (-not $Preset -and -not $Allies -and -not $Axis) {
    $names = Get-ChildItem (Join-Path $PSScriptRoot 'presets') -Filter *.cfg | ForEach-Object { $_.BaseName }
    Write-Host "`nBot difficulty presets:`n"
    for ($i = 0; $i -lt $names.Count; $i++) {
        $d = (Get-Content (Join-Path $PSScriptRoot "presets\$($names[$i]).cfg") -First 1) -replace '^//\s*', ''
        Write-Host ("  [{0}] {1}" -f ($i + 1), $d)
    }
    $pick = Read-Host "`nChoose 1-$($names.Count)"
    $Preset = $names[[int]$pick - 1]
}

if ($Preset) {
    foreach ($kv in (Get-Preset $Preset)) { $null = Invoke-PmlRcon "set $($kv[0]) $($kv[1])" $Port $cfg.rconPassword }
    Write-Host "Applied preset '$Preset' to both teams."
}
if ($Allies) { $null = Invoke-PmlRcon "set pml_difficulty_allies $(LevelOf $Allies)" $Port $cfg.rconPassword; Write-Host "Team 'allies' -> $Allies" }
if ($Axis)   { $null = Invoke-PmlRcon "set pml_difficulty_axis $(LevelOf $Axis)" $Port $cfg.rconPassword;   Write-Host "Team 'axis'   -> $Axis" }
$r = Invoke-PmlRcon 'pml_difficulty' $Port $cfg.rconPassword
if ($r) { Write-Host "Server says: $($r.Trim())" } else { Write-Warning 'No reply from the server (wrong port or rcon password?).' }
