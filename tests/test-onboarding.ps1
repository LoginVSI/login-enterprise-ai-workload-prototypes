# Lightweight Windows checks. Run after setup, with the prototype launchers stopped.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$preflight = Join-Path $root 'scripts/preflight.ps1'
. (Join-Path $root 'scripts/onboarding.ps1')

if ($PSVersionTable.PSEdition -eq 'Desktop' -and (Get-Module -ListAvailable PSReadLine)) {
    Import-Module PSReadLine
}
if ((Get-WindowsArchitecture { 'ARM64' }) -cne 'Arm64' -or
    (Get-WindowsArchitecture { 'AMD64' }) -cne 'X64' -or
    (Get-WindowsArchitecture { $null }) -cne 'Unknown' -or
    (Get-WindowsArchitecture { 'unrecognized' }) -cne 'Unknown' -or
    (Get-WindowsArchitecture { throw 'Test-only unavailable metadata' }) -cne 'Unknown') {
    throw 'Architecture detection did not normalize a machine value or safely handle unavailable metadata.'
}

function Assert-Check {
    param($Report, [string]$Id, [string]$Expected)
    $actual = ($Report.checks | Where-Object id -eq $Id).status
    if ($actual -ne $Expected) { throw "$Id expected $Expected, got $actual." }
}

$mock = & $preflight -Mode mock -AsObject
Assert-Check $mock dependencies PASS
Assert-Check $mock ollama_server 'NOT APPLICABLE'
if ($mock.exitCode -eq 1) { throw 'Mock preflight reported a blocker.' }
if ($mock.architecture -cne (Get-WindowsArchitecture)) { throw 'Unexpected architecture in preflight output.' }

$secret = 'fixture-password'
$bad = & $preflight -Mode hosted -EndpointUrl "https://user:${secret}@internal.example/v1" -Model 'private-model' -AsObject
Assert-Check $bad hosted_configuration FAIL
Assert-Check $bad ollama_server 'NOT APPLICABLE'
if ($bad.exitCode -ne 1) { throw 'Invalid hosted configuration did not fail preflight.' }
$serialized = $bad | ConvertTo-Json -Depth 5
if ($serialized -match 'fixture-password|internal\.example|private-model') { throw 'Diagnostics leaked fixture settings.' }

$hosted = & $preflight -Mode hosted -EndpointUrl 'https://fixture.example/v1' -Model 'fixture-model' -AsObject
Assert-Check $hosted hosted_configuration PASS
Assert-Check $hosted ollama_cli 'NOT APPLICABLE'
if ($hosted.readiness.inference -ne 'not_tested') { throw 'Hosted configuration check marked inference verified.' }
$unspecified = & $preflight -Mode hosted -AsObject
Assert-Check $unspecified hosted_configuration WARNING
if ($unspecified.exitCode -ne 2) { throw 'A warning-only preflight did not return 2.' }

$listener = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 5000)
try {
    $listener.Start()
    $busy = & $preflight -Mode mock -AsObject
    Assert-Check $busy port FAIL
    Assert-Check $busy instance WARNING
    if (!$listener.Server.IsBound) { throw 'Preflight interfered with an existing listener.' }
}
finally { $listener.Stop() }

$json = & $preflight -Mode mock -Json | ConvertFrom-Json
$exit = $LASTEXITCODE
if ($json.readiness.application -ne 'not_verified' -or $json.exitCode -ne $exit) {
    throw 'Unexpected JSON readiness or exit code.'
}
Write-Host 'Onboarding preflight checks passed.'
