#Requires -Version 5.1
<#
  Verify-Hxmcord.ps1 - check hxmcord.exe before you run it.

  Hashes the file and compares it against the published SHA256SUMS.txt
  (the repo copy by default), then reports the Authenticode signature
  when one exists.

  usage:
      powershell -ExecutionPolicy Bypass -File Verify-Hxmcord.ps1 -Path .\hxmcord.exe
      ... -Sums .\SHA256SUMS.txt          (use a local sums file instead)
      ... -SumsUrl https://...            (pin your own mirror)
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Path,

    [string]$Sums,

    [string]$SumsUrl = 'https://raw.githubusercontent.com/notherveo/hxmcord/main/SHA256SUMS.txt'
)

$ErrorActionPreference = 'Stop'
try {
    [Net.ServicePointManager]::SecurityProtocol = `
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

if (-not (Test-Path -LiteralPath $Path)) { throw "no such file: $Path" }

if (-not $Sums) {
    Write-Host "  fetching $SumsUrl"
    $ProgressPreference = 'SilentlyContinue'
    $Sums = Join-Path $env:TEMP 'hxmcord-SHA256SUMS.txt'
    Invoke-WebRequest -Uri $SumsUrl -OutFile $Sums -UseBasicParsing
}
if (-not (Test-Path -LiteralPath $Sums)) { throw "no such sums file: $Sums" }

$lines = @(Get-Content -LiteralPath $Sums | Where-Object { $_ -match 'hxmcord\.exe' })
if ($lines.Count -eq 0) { throw "$Sums has no hxmcord.exe line" }

$actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLower()
$match  = $lines |
          Where-Object { ($_ -split '\s+')[0].ToLower() -eq $actual } |
          Select-Object -First 1

Write-Host ''
Write-Host "  file      $Path"
Write-Host "  actual    $actual"
Write-Host "  sums      $($lines.Count) published hash(es) checked"
if ($match) { Write-Host "  matched   $($match.Trim())" }

$sig = Get-AuthenticodeSignature -LiteralPath $Path
if ($sig.Status -eq 'Valid' -and $sig.SignerCertificate) {
    Write-Host "  publisher $($sig.SignerCertificate.Subject)"
} else {
    Write-Host "  publisher unsigned ($($sig.Status)) - the hash above is the check that matters"
}
Write-Host ''

if ($match) {
    Write-Host '  MATCH - this is a published build.' -ForegroundColor Green
    exit 0
}

Write-Host '  MISMATCH - do not run this file. Re-download from the releases page.' -ForegroundColor Red
exit 2
