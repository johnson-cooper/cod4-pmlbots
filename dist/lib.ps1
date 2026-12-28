# Shared helpers for the PMLBots scripts (dot-sourced; not run directly).
$ErrorActionPreference = 'Stop'
$script:Home_ = $PSScriptRoot
$script:ConfigPath = Join-Path $PSScriptRoot 'config.json'

function Get-PmlConfig {
    if (-not (Test-Path $script:ConfigPath)) { throw "config.json not found next to the scripts. Run Install.bat first." }
    Get-Content $script:ConfigPath -Raw | ConvertFrom-Json
}

function Get-Preset([string]$Name) {
    $f = Join-Path $PSScriptRoot "presets\$Name.cfg"
    if (-not (Test-Path $f)) {
        $names = (Get-ChildItem (Join-Path $PSScriptRoot 'presets') -Filter *.cfg | ForEach-Object { $_.BaseName }) -join ', '
        throw "Unknown preset '$Name'. Available: $names"
    }
    # returns @( @('dvar','value'), ... ) from 'set dvar value' lines
    Get-Content $f | ForEach-Object {
        if ($_ -match '^\s*set\s+(\S+)\s+(.+?)\s*$') { ,@($Matches[1], $Matches[2].Trim('"')) }
    }
}

# Sends one rcon command to the local server over UDP and returns the reply text.
function Invoke-PmlRcon([string]$Command, [int]$Port, [string]$Password) {
    $udp = New-Object System.Net.Sockets.UdpClient
    try {
        $udp.Client.ReceiveTimeout = 2500
        $udp.Connect('127.0.0.1', $Port)
        $prefix = [byte[]](255,255,255,255)
        $body = [System.Text.Encoding]::ASCII.GetBytes("rcon `"$Password`" $Command")
        $null = $udp.Send(($prefix + $body), $prefix.Length + $body.Length)
        $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
        try { $r = $udp.Receive([ref]$ep) } catch { return '' }
        [System.Text.Encoding]::ASCII.GetString($r, 4, $r.Length - 4)
    } finally { $udp.Close() }
}

function Test-PmlServerRunning { [bool](Get-Process cod4x18_dedrun -ErrorAction SilentlyContinue) }
