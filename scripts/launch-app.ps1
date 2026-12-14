# Shared launcher. Keep provider settings and credentials scoped to the child app invocation.
function Start-PrototypeApp {
    param([string]$Root, [hashtable]$Settings, [switch]$Interactive, [string]$EdgePath)

    $python = Join-Path $Root '.venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $python -PathType Leaf)) {
        throw 'Virtual environment not found. Run scripts\setup.ps1 first.'
    }

    $previous = @{}
    Push-Location $Root
    try {
        if ($Interactive) { $Settings['PROTOTYPE_EDGE_PATH'] = $EdgePath }
        foreach ($name in $Settings.Keys) {
            $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
            [Environment]::SetEnvironmentVariable($name, $Settings[$name], 'Process')
        }
        if ($Interactive) {
            & $python -m scripts.serve_interactive
        }
        else {
            & $python -m app.server
        }
        if ($LASTEXITCODE -ne 0) { throw "The prototype exited with code $LASTEXITCODE." }
    }
    finally {
        foreach ($name in $previous.Keys) {
            [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
        }
        Pop-Location
    }
}
