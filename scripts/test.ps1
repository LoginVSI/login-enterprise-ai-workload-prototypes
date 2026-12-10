# Run the network-free test suite and preserve its exit code.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$python = Join-Path $root '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python -PathType Leaf)) {
    throw 'Virtual environment not found. Run scripts\setup.ps1 first.'
}

Push-Location $root
try {
    & $python -m pytest -p no:cacheprovider tests -v
    $testExit = $LASTEXITCODE
}
finally {
    Pop-Location
}
exit $testExit
