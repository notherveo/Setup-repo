#Requires -Version 5.1
<#
  Try-Hxmcord.ps1 - run hxmcord.exe inside Windows Sandbox.

  Needs Windows 10/11 Pro, Enterprise or Education. Nothing installs on the
  host: the sandbox is a disposable Windows VM. Layout created under $Root:

      app\    read-only  - the hash-verified exe + its launcher
      work\   read-write - input\, output\, logs\   (stays on your PC)
      cache\  read-write - browser cache (survives between sandbox sessions)

  The licence binds to the machine that activates it, and a sandbox is a new
  machine every boot - use this to inspect and trial the build. For daily
  running see SAFE-RUN.md (persistent VM pattern).

  usage:
      powershell -ExecutionPolicy Bypass -File Try-Hxmcord.ps1
      ... -ExePath .\hxmcord.exe     (stage a local file instead of downloading)
      ... -Clean                     (wipe the staged app folder first)
      ... -Update                    (re-download the latest release)
#>
[CmdletBinding()]
param(
    [string]$ExePath,
    [string]$Root = (Join-Path $env:USERPROFILE 'hxmcord-sandbox'),
    [string]$Channel = 'msedge',
    [string]$SumsUrl = 'https://raw.githubusercontent.com/notherveo/hxmcord/main/SHA256SUMS.txt',
    [string]$ExeUrl  = 'https://github.com/notherveo/hxmcord/releases/latest/download/hxmcord.exe',
    [switch]$Clean,
    [switch]$Update
)

$ErrorActionPreference = 'Stop'
try {
    [Net.ServicePointManager]::SecurityProtocol = `
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

function Say([string]$msg) { Write-Host "  $msg" }

# ---- preflight -------------------------------------------------------------
$wsbExe = Join-Path $env:WINDIR 'System32\WindowsSandbox.exe'
if (-not (Test-Path -LiteralPath $wsbExe)) {
    Write-Host ''
    Write-Host '  Windows Sandbox is not available on this PC.' -ForegroundColor Yellow
    Write-Host '  It ships with Windows 10/11 Pro, Enterprise and Education only.'
    Write-Host ''
    Write-Host '  one-time enable, in an admin PowerShell, then reboot:'
    Write-Host ''
    Write-Host '    dism /online /Enable-Feature /FeatureName:Containers-DisposableClientVM /All /NoRestart'
    Write-Host ''
    Write-Host '  on Home edition use Sandboxie-Plus or a VM - see SAFE-RUN.md.'
    exit 1
}

$App   = Join-Path $Root 'app'
$Work  = Join-Path $Root 'work'
$Cache = Join-Path $Root 'cache'
$BrowserCache = Join-Path $Cache 'browsers'

if ($Clean -and (Test-Path -LiteralPath $App)) { Remove-Item -LiteralPath $App -Recurse -Force }
foreach ($d in @($App, $Work, $BrowserCache)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }

# ---- stage the exe ---------------------------------------------------------
$exe = Join-Path $App 'hxmcord.exe'
if ($ExePath) {
    if (-not (Test-Path -LiteralPath $ExePath)) { throw "no such file: $ExePath" }
    Copy-Item -LiteralPath $ExePath -Destination $exe -Force
    Say "staged from $ExePath"
} elseif ((-not (Test-Path -LiteralPath $exe)) -or $Update) {
    Say 'downloading the latest release...'
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri $ExeUrl -OutFile $exe -UseBasicParsing
    Say ("downloaded {0:N1} MB" -f ((Get-Item -LiteralPath $exe).Length / 1MB))
} else {
    Say 'using the staged copy (pass -Update to fetch the latest release)'
}

# ---- verify against the published hashes -----------------------------------
Say "fetching $SumsUrl"
$ProgressPreference = 'SilentlyContinue'
$sumsFile = Join-Path $env:TEMP 'hxmcord-SHA256SUMS.txt'
try {
    Invoke-WebRequest -Uri $SumsUrl -OutFile $sumsFile -UseBasicParsing
} catch {
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    throw "could not fetch SHA256SUMS.txt ($($_.Exception.Message)) - refusing to run an unverified exe."
}
$lines = @(Get-Content -LiteralPath $sumsFile | Where-Object { $_ -match 'hxmcord\.exe' })
if ($lines.Count -eq 0) {
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    throw 'SHA256SUMS.txt has no hxmcord.exe line - refusing.'
}
$actual = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLower()
$match = $lines |
         Where-Object { ($_ -split '\s+')[0].ToLower() -eq $actual } |
         Select-Object -First 1
if (-not $match) {
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    throw ("sha256 MISMATCH against every published hash.`n" +
           "    this file: $actual`n" +
           "  the staged copy was deleted - do not run it; grab a fresh one from the releases page.")
}
Say "sha256 ok: $actual  [$($match.Trim())]"

# ---- work folder: seed config (keeps the read-only app dir read-only) ------
$cfgDir = Join-Path $Work 'input'
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfg = Join-Path $cfgDir 'config.json'
if (-not (Test-Path -LiteralPath $cfg)) {
    '{"licence": {"auto_update": false}}' | Set-Content -LiteralPath $cfg -Encoding ASCII
    Say 'seeded work\input\config.json (auto-update off in the sandbox; this launcher updates the exe)'
}

# ---- sandbox launcher ------------------------------------------------------
$channelArg = if ([string]::IsNullOrEmpty($Channel)) { '--channel ""' } else { "--channel $Channel" }
$entry = @"
@echo off
title hxmcord - Windows Sandbox
setlocal
set "HXM_HOME=C:\hxmcord\work"
set "PLAYWRIGHT_BROWSERS_PATH=C:\hxmcord\cache\browsers"
cd /d C:\hxmcord\app
echo.
echo   hxmcord - inside Windows Sandbox
echo   workspace  %HXM_HOME%   (lives on your PC, survives the sandbox)
echo   browser    $channelArg
echo.
echo   -- file checks, no licence needed --
echo.
hxmcord.exe --version
hxmcord.exe --selftest
hxmcord.exe --check-files
hxmcord.exe --driver-check
echo.
echo   -- the tool --
echo   a sandbox machine is new every boot, so the licence gate treats each
echo   session as a new computer. for daily runs use the VM pattern in SAFE-RUN.md.
echo.
hxmcord.exe $channelArg
echo.
echo   run finished. results: hxmcord-sandbox\work\output
pause
"@
Set-Content -LiteralPath (Join-Path $App 'sandbox-entry.cmd') -Value ($entry -replace "`r?`n", "`r`n") -Encoding ASCII

# ---- sandbox definition ----------------------------------------------------
$esc = { param($p) [System.Security.SecurityElement]::Escape($p) }
$wsbXml = @"
<Configuration>
  <MappedFolders>
    <MappedFolder>
      <HostFolder>$(& $esc $App)</HostFolder>
      <SandboxFolder>C:\hxmcord\app</SandboxFolder>
      <ReadOnly>true</ReadOnly>
    </MappedFolder>
    <MappedFolder>
      <HostFolder>$(& $esc $Work)</HostFolder>
      <SandboxFolder>C:\hxmcord\work</SandboxFolder>
      <ReadOnly>false</ReadOnly>
    </MappedFolder>
    <MappedFolder>
      <HostFolder>$(& $esc $Cache)</HostFolder>
      <SandboxFolder>C:\hxmcord\cache</SandboxFolder>
      <ReadOnly>false</ReadOnly>
    </MappedFolder>
  </MappedFolders>
  <Networking>Enable</Networking>
  <vGPU>Enable</vGPU>
  <ClipboardRedirection>Enable</ClipboardRedirection>
  <LogonCommand>
    <Command>cmd /c C:\hxmcord\app\sandbox-entry.cmd</Command>
  </LogonCommand>
</Configuration>
"@
$wsbFile = Join-Path $Root 'run.wsb'
Set-Content -LiteralPath $wsbFile -Value ($wsbXml -replace "`r?`n", "`r`n") -Encoding ASCII

Say 'booting Windows Sandbox...'
Start-Process -FilePath $wsbExe -ArgumentList "`"$wsbFile`""
Write-Host ''
Write-Host '  Sandbox is up. Close its window when you are done - nothing stays behind.' -ForegroundColor Green
Write-Host "  If the VM fails to start, open $wsbFile and set <vGPU>Disable</vGPU>, then run that file directly."
