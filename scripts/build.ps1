<# Stages build/pmlbots (and deploys to server/run/mods/pmlbots) from:
   1. official Promod LIVE 2.20 EU binaries (server/dl/pml/pml220: mod.ff, iwds)  [binary only, not committed]
   2. Promod GSC source (refs/promod4) - promod's maps/, promod/ source overrides
   3. Bot Warfare source (refs/iw3_bot_warfare) scripts, maps, scriptdata
   4. src/overlay (our changes; wins over everything)
   Only writes under build/ and server/run/mods/pmlbots. #>
param([switch]$Deploy,[switch]$WithPromodSource)
$root=Resolve-Path (Join-Path $PSScriptRoot '..')
$stage=Join-Path $root 'build\pmlbots'
if(Test-Path $stage){ if((Resolve-Path $stage).Path -notlike "$root\build\*"){throw 'unsafe stage path'}; Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$root\server\dl\pml\pml220\*" $stage -Force
if($WithPromodSource){ foreach($d in 'maps','promod'){ Copy-Item "$root\refs\promod4\$d" $stage -Recurse -Force } }
foreach($d in 'maps','scripts','scriptdata'){ Copy-Item "$root\src\bw\$d" $stage -Recurse -Force }
Copy-Item "$root\src\overlay\*" $stage -Recurse -Force
"staged $stage"
if($Deploy){
  if(Get-Process cod4x18_dedrun -ea 0){ throw 'Stop the server first (taskkill /F /IM cod4x18_dedrun.exe)' }
  $runDir=if($env:PMLBOTS_RUN){$env:PMLBOTS_RUN}elseif(Test-Path 'C:\pmlbots_server\run'){'C:\pmlbots_server\run'}else{"$root\server\run"}
  $dst="$runDir\mods\pmlbots"
  robocopy $stage $dst /MIR /XF qconsole.log games_mp.log /NFL /NDL /NJH /NJS /np | Out-Null
  if($LASTEXITCODE -ge 8){ throw "robocopy failed $LASTEXITCODE" }
  "deployed $dst"
}
