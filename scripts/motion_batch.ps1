<# Runs several maps in parallel (one isolated server instance each), then writes one stuck/loop/spin summary.
   motion_batch.ps1 -Maps mp_backlot,mp_crash -Minutes 13 -Tag final [-BasePort 28981]
   Logs are copied to build/motion/<Tag>_<map>.log, the summary to build/motion/<Tag>_summary.txt #>
param([Parameter(Mandatory)][string[]]$Maps, [double]$Minutes = 13, [string]$Tag = 'final', [int]$BasePort = 28981)
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out = Join-Path $root 'build\motion'
New-Item -ItemType Directory -Force $out | Out-Null
$i = 0
foreach ($m in $Maps) {
    $port = $BasePort + $i; $i++
    Start-Process powershell -ArgumentList '-NoProfile', '-File', (Join-Path $root 'scripts\motion_test.ps1'), '-Map', $m, '-Port', $port, '-Minutes', $Minutes, '-NoAnalyze' -WindowStyle Hidden
}
Start-Sleep -Seconds ([int](($Minutes + 1.5) * 60))
$sum = Join-Path $out "${Tag}_summary.txt"
Remove-Item $sum -ErrorAction SilentlyContinue
foreach ($m in $Maps) {
    $src = Join-Path $root "server\inst\$m\mods\pmlbots\games_mp.log"
    $dst = Join-Path $out "${Tag}_$m.log"
    Copy-Item $src $dst -Force
    $err = (Select-String -Path (Join-Path $root "server\inst\$m\mods\pmlbots\qconsole.log") -Pattern 'script runtime error|script compile error' -ErrorAction SilentlyContinue | Measure-Object).Count
    $wd = (Select-String -Path $dst -Pattern 'pml: watchdog' | Measure-Object).Count
    $cut = (Select-String -Path $dst -Pattern 'link validation' | Select-Object -First 1)
    "=== $m  script_errors=$err watchdog_lines=$wd  $($cut.Line.Trim())" | Add-Content $sum
    python (Join-Path $root 'scripts\analyze_motion.py') $dst --examples 8 | Add-Content $sum
}
"done $Tag" | Add-Content $sum
