<# PMLBots installer. Run via Install.bat (double-click).
   What it does (nothing outside these folders is touched):
     1. finds your Call of Duty 4 install (Steam) and your CoD4x client data
     2. downloads Promod LIVE 2.20 EU (from the official promod/promod4 GitHub release, SHA-256 checked)
        and the CoD4x dedicated server 21.3 (official callofduty4x release, SHA-256 checked)
     3. builds a SEPARATE server folder (hard links to your game files - no extra disk space on the same drive)
     4. installs the 'pmlbots' mod into the server folder and adds Mods\pmlbots (Promod files only) to your game folder
   It never edits your game's main\ or zone\ folders, never replaces game exes/dlls, and never connects to public servers.
   Options: -GamePath <dir>  -ServerDir <dir>  -Port 28961  -SkipClientMod #>
param([string]$GamePath, [string]$ServerDir, [int]$Port = 28961, [switch]$SkipClientMod)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$root = $PSScriptRoot
if (-not $ServerDir) { $ServerDir = Join-Path $root 'server' }

$Downloads = @(
    @{ Name = 'Promod LIVE 2.20 EU'; File = 'promodlive220_eu.zip'
       Url = 'https://github.com/promod/promod4/releases/download/v2.20/promodlive220_eu.zip'
       Sha256 = 'c53e18a333fe62a088b54502d0a3693437a5cd2a26b91a9f6030e46ddd7dd5da' },
    @{ Name = 'CoD4x server 21.3'; File = 'cod4x18_dedrun.exe'
       Url = 'https://github.com/callofduty4x/CoD4x_Server/releases/download/21.3/cod4x18_dedrun.exe'
       Sha256 = 'fb4cb76d3f6f03e2b18c497ba88067038a73d74487652b667a9bc8dd9ed56cc4' }
)

function Step($m) { Write-Host "`n== $m" -ForegroundColor Cyan }

function Find-Cod4 {
    $cands = New-Object System.Collections.Generic.List[string]
    $steam = $null
    foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        try { $p = Get-ItemProperty $k -ErrorAction Stop; if ($p.SteamPath) { $steam = $p.SteamPath } elseif ($p.InstallPath) { $steam = $p.InstallPath }; if ($steam) { break } } catch {}
    }
    if ($steam) {
        $cands.Add((Join-Path $steam 'steamapps\common\Call of Duty 4'))
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
                $cands.Add((Join-Path ($m.Groups[1].Value -replace '\\\\', '\') 'steamapps\common\Call of Duty 4'))
            }
        }
    }
    foreach ($d in 'C', 'D', 'E', 'F') {
        $cands.Add("${d}:\Games\steamapps\common\Call of Duty 4")
        $cands.Add("${d}:\SteamLibrary\steamapps\common\Call of Duty 4")
        $cands.Add("${d}:\Program Files (x86)\Steam\steamapps\common\Call of Duty 4")
    }
    $cands | Where-Object { Test-Path (Join-Path $_ 'iw3mp.exe') } | Select-Object -First 1
}

function Get-VerifiedDownload($d, $dir) {
    $dest = Join-Path $dir $d.File
    if (Test-Path $dest) {
        if ((Get-FileHash $dest -Algorithm SHA256).Hash -ieq $d.Sha256) { Write-Host "  $($d.Name): already downloaded"; return $dest }
        Remove-Item $dest -Force
    }
    Write-Host "  downloading $($d.Name) ..."
    Invoke-WebRequest -Uri $d.Url -OutFile $dest -UseBasicParsing
    $h = (Get-FileHash $dest -Algorithm SHA256).Hash
    if ($h -ine $d.Sha256) { Remove-Item $dest -Force; throw "SHA-256 mismatch for $($d.Name) (got $h). Refusing to continue." }
    Write-Host "  $($d.Name): SHA-256 OK"
    $dest
}

# Reads the CRC32 of every non-empty entry (central-directory order) from a zip/iwd without extracting it.
function Get-ZipCrcs([string]$Path) {
    $fs = [System.IO.File]::OpenRead($Path); $br = New-Object System.IO.BinaryReader($fs)
    try {
        $len = $fs.Length; $scan = [Math]::Min($len, 66000); $fs.Position = $len - $scan
        $tail = $br.ReadBytes([int]$scan); $eocd = -1
        for ($i = $tail.Length - 22; $i -ge 0; $i--) { if ($tail[$i] -eq 0x50 -and $tail[$i+1] -eq 0x4b -and $tail[$i+2] -eq 5 -and $tail[$i+3] -eq 6) { $eocd = $i; break } }
        if ($eocd -lt 0) { throw "Not a zip: $Path" }
        $count = [BitConverter]::ToUInt16($tail, $eocd + 10); $cdOff = [BitConverter]::ToUInt32($tail, $eocd + 16)
        $fs.Position = $cdOff; $crcs = New-Object System.Collections.Generic.List[uint32]
        for ($n = 0; $n -lt $count; $n++) {
            $h = $br.ReadBytes(46)
            if ([BitConverter]::ToUInt32($h, 0) -ne 0x02014b50) { throw "Bad central directory in $Path" }
            $crc = [BitConverter]::ToUInt32($h, 16); $size = [BitConverter]::ToUInt32($h, 24)
            $skip = [BitConverter]::ToUInt16($h, 28) + [BitConverter]::ToUInt16($h, 30) + [BitConverter]::ToUInt16($h, 32)
            $null = $br.ReadBytes($skip)
            if ($size -gt 0) { $crcs.Add($crc) }
        }
        ,$crcs
    } finally { $br.Close(); $fs.Close() }
}

function Link-Or-Copy([string]$Src, [string]$Dst) {
    if (Test-Path $Dst) { return }
    try { $null = New-Item -ItemType HardLink -Path $Dst -Value $Src -ErrorAction Stop } catch { Copy-Item $Src $Dst }
}

# ---------------------------------------------------------------------------------------------------
Step 'Locating Call of Duty 4'
if (-not $GamePath) { $GamePath = Find-Cod4 }
if (-not $GamePath -or -not (Test-Path (Join-Path $GamePath 'iw3mp.exe'))) {
    throw "Could not find Call of Duty 4. Re-run with:  Install.bat -GamePath `"D:\path\to\Call of Duty 4`""
}
$GamePath = (Resolve-Path $GamePath).Path
Write-Host "  game: $GamePath"
if (-not (Test-Path (Join-Path $GamePath 'main\iw_00.iwd'))) { throw "main\iw_00.iwd not found in $GamePath - is this a full CoD4 install?" }

Step 'Checking for the CoD4x client'
$cx = Join-Path $env:LOCALAPPDATA 'CallofDuty4MW'
$cxIwd = Join-Path $cx 'main\jcod4x_00.iwd'; $cxFf = Join-Path $cx 'zone\cod4x_patchv2.ff'
if (-not ((Test-Path $cxIwd) -and (Test-Path $cxFf))) {
    throw "CoD4x client data not found in $cx. Install the CoD4x client first (https://cod4x.ovh), start the game once, then run this installer again."
}
Write-Host "  CoD4x client data: $cx"

Step 'Downloading Promod and the CoD4x server (checksums verified)'
$dl = Join-Path $root 'downloads'; $null = New-Item -ItemType Directory -Force $dl
$files = @{}; foreach ($d in $Downloads) { $files[$d.File] = Get-VerifiedDownload $d $dl }
$pmlDir = Join-Path $dl 'promod'
if (Test-Path $pmlDir) { Remove-Item $pmlDir -Recurse -Force }
Expand-Archive $files['promodlive220_eu.zip'] -DestinationPath $pmlDir
$pml220 = Join-Path $pmlDir 'pml220'
foreach ($f in 'mod.ff', 'pml220.iwd', 'z_c_r.iwd') { if (-not (Test-Path (Join-Path $pml220 $f))) { throw "Promod zip is missing pml220\$f" } }

Step "Building the separate server folder: $ServerDir"
foreach ($d in 'main', 'zone', 'usermaps\cod4x_patchv2', 'mods\pmlbots') { $null = New-Item -ItemType Directory -Force (Join-Path $ServerDir $d) }
$sameVol = ((Split-Path $GamePath -Qualifier) -ieq (Split-Path $ServerDir -Qualifier))
if (-not $sameVol) { Write-Warning 'Game and server folder are on different drives: copying instead of linking (about 6 GB, takes a few minutes).' }
Get-ChildItem (Join-Path $GamePath 'main') -Filter *.iwd -File | ForEach-Object { Link-Or-Copy $_.FullName (Join-Path $ServerDir "main\$($_.Name)") }
Get-ChildItem (Join-Path $GamePath 'zone') -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring((Join-Path $GamePath 'zone').Length).TrimStart('\')
    $dst = Join-Path $ServerDir "zone\$rel"; $null = New-Item -ItemType Directory -Force (Split-Path $dst)
    Link-Or-Copy $_.FullName $dst
}
Copy-Item $files['cod4x18_dedrun.exe'] (Join-Path $ServerDir 'cod4x18_dedrun.exe') -Force
Copy-Item $cxIwd (Join-Path $ServerDir 'main\jcod4x_00.iwd') -Force
Copy-Item $cxFf (Join-Path $ServerDir 'usermaps\cod4x_patchv2\cod4x_patchv2.ff') -Force

# Server-only pack that tells a CoD4x server about the stock localized IWDs (without it Promod's sv_pure 1 rejects
# every client with "Impure client detected").
$xb = Join-Path $ServerDir 'main\xbase_00.iwd'
if (Test-Path $xb) { Remove-Item $xb -Force }
$zip = [System.IO.Compression.ZipFile]::Open($xb, 'Create')
try {
    foreach ($loc in Get-ChildItem (Join-Path $GamePath 'main') -Filter 'localized_*.iwd' -File) {
        $crcs = Get-ZipCrcs $loc.FullName
        $bytes = New-Object byte[] ($crcs.Count * 4)
        for ($i = 0; $i -lt $crcs.Count; $i++) { [BitConverter]::GetBytes([uint32]$crcs[$i]).CopyTo($bytes, $i * 4) }
        $e = $zip.CreateEntry("addiwdheaders/$([IO.Path]::GetFileNameWithoutExtension($loc.Name)).sum", 'Optimal')
        $s = $e.Open(); $s.Write($bytes, 0, $bytes.Length); $s.Close()
        Write-Host "  $($loc.Name): $($crcs.Count) entries"
    }
} finally { $zip.Dispose() }

Step 'Installing the pmlbots mod'
$modSrc = Join-Path $root 'pmlbots'
if (-not (Test-Path $modSrc)) { throw "pmlbots\ folder missing next to the installer (incomplete download?)." }
$modDst = Join-Path $ServerDir 'mods\pmlbots'
Copy-Item "$pml220\*" $modDst -Force
Copy-Item "$modSrc\*" $modDst -Recurse -Force
Write-Host "  server mod: $modDst"
if (-not $SkipClientMod) {
    $cm = Join-Path $GamePath 'Mods\pmlbots'; $null = New-Item -ItemType Directory -Force $cm
    foreach ($f in 'mod.ff', 'pml220.iwd', 'z_c_r.iwd') { Copy-Item (Join-Path $pml220 $f) $cm -Force }
    Write-Host "  game mod (Promod files only): $cm"
}

Step 'Writing config'
$rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider; $b = New-Object byte[] 12; $rng.GetBytes($b)
$pw = ([Convert]::ToBase64String($b) -replace '[^A-Za-z0-9]', 'x')
@{ gamePath = $GamePath; serverDir = $ServerDir; port = $Port; rconPassword = $pw } | ConvertTo-Json | Set-Content (Join-Path $root 'config.json') -Encoding ASCII

Write-Host "`nDone." -ForegroundColor Green
Write-Host "  1. Start-Server.bat            (add a preset name, e.g.  Start-Server.bat elite)"
Write-Host "  2. Play.bat                    (launches CoD4x and joins 127.0.0.1:$Port)"
Write-Host "  3. Set-Difficulty.bat          (change bot difficulty any time, no restart)"
