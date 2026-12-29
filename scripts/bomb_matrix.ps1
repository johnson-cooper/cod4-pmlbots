<# Runs (map, preset) pairs in groups of $Parallel local servers, copies each log to build\motion\<Tag>_<preset>_<map>.log.
   scripts\bomb_matrix.ps1 -Tag m1 -Maps mp_crash,mp_backlot -Presets veteran,elite -Parallel 3 -Minutes 12 #>
param([Parameter(Mandatory)][string]$Tag, [string[]]$Maps = @('mp_backlot','mp_crash','mp_crossfire','mp_citystreets','mp_strike','mp_vacant'),
      [string[]]$Presets = @('veteran','elite'), [int]$Parallel = 3, [double]$Minutes = 12, [int]$BasePort = 28981)
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out = Join-Path $root 'build\motion'; New-Item -ItemType Directory -Force $out | Out-Null
$jobs = @(); foreach ($p in $Presets) { foreach ($m in $Maps) { $jobs += ,@($m, $p) } }
$sum = Join-Path $out "${Tag}_summary.txt"; Remove-Item $sum -ErrorAction SilentlyContinue
for ($g = 0; $g -lt $jobs.Count; $g += $Parallel) {
    $grp = $jobs[$g..([Math]::Min($g + $Parallel, $jobs.Count) - 1)]
    # one instance folder per map: never run the same map twice in a group
    $port = $BasePort
    foreach ($j in $grp) {
        Start-Process powershell -ArgumentList '-NoProfile','-File',(Join-Path $root 'scripts\motion_test.ps1'),'-Map',$j[0],'-Port',$port,'-Minutes',$Minutes,'-Preset',$j[1],'-NoAnalyze' -WindowStyle Hidden
        $port++
    }
    Start-Sleep -Seconds ([int](($Minutes + 1.5) * 60))
    foreach ($j in $grp) {
        $src = Join-Path $root "server\inst\$($j[0])\mods\pmlbots"
        $dst = Join-Path $out "${Tag}_$($j[1])_$($j[0]).log"
        Copy-Item (Join-Path $src 'games_mp.log') $dst -Force
        $err = (Select-String -Path (Join-Path $src 'qconsole.log') -Pattern 'script runtime error|script compile error' -ErrorAction SilentlyContinue | Measure-Object).Count
        "$($j[1]) $($j[0]) script_errors=$err" | Add-Content $sum
    }
}
"done $Tag" | Add-Content $sum
