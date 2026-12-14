# Install the pinned prototype environment using the Python on PATH.
[CmdletBinding()]
param([switch]$Repair)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'onboarding.ps1')
$root = Split-Path -Parent $PSScriptRoot
# Keep two setup consoles from modifying the same virtual environment at once.
$rootHash = [Security.Cryptography.SHA256]::Create()
try {
    $name = [BitConverter]::ToString($rootHash.ComputeHash([Text.Encoding]::UTF8.GetBytes($root.ToUpperInvariant())))
}
finally { $rootHash.Dispose() }
$setupMutex = New-Object System.Threading.Mutex($false, "Local\AIKnowledgeWorkerSetup-$name")
$locked = $false
try {
    try { $locked = $setupMutex.WaitOne(0) }
    catch [System.Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Setup is already running in another PowerShell window for this extraction.' }

    $venv = Join-Path $root '.venv'
    $python = Join-Path $venv 'Scripts\python.exe'
    $version = Get-PythonVersion $python $root -RequireVenv
    $state = 'broken'
    if ($version -ge $minimumPython -and (Test-Path -LiteralPath (Join-Path $venv 'pyvenv.cfg') -PathType Leaf)) {
        $state = Get-PrototypeDependencyState $python $root
    }
    if ($state -eq 'ready') {
        Write-Host 'Setup complete. The existing virtual environment already has the pinned dependencies.'
        return
    }

    if ($state -eq 'broken' -or $Repair) {
        $existing = Test-Path -LiteralPath $venv
        if ($existing -and !$Repair) {
            throw 'The virtual environment is broken or unsupported. Rerun scripts\setup.ps1 -Repair to back it up and recreate it.'
        }
        $base = Get-Command python -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ((Get-PythonVersion $base.Source $root) -lt $minimumPython) {
            throw 'Python 3.11 or newer is required on PATH. See https://www.python.org/downloads/windows/. Check whether python points to the Microsoft Store alias.'
        }
        if ($existing) {
            $original = Get-Item -LiteralPath $venv -Force
            if ($original.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw 'The .venv path is a link. Use a fresh extraction to recreate the virtual environment.'
            }
            $backup = [IO.Path]::GetFullPath("$venv.backup-$([guid]::NewGuid().ToString('N'))")
            if ((Split-Path -Parent $original.FullName) -ne $root -or (Split-Path -Parent $backup) -ne $root) {
                throw 'The virtual environment must stay inside the prototype directory.'
            }
            Move-Item -LiteralPath $original.FullName -Destination $backup
            Write-Host "Saved the previous environment as $(Split-Path -Leaf $backup)."
        }
        & $base.Source -I -m venv $venv
        if ($LASTEXITCODE -ne 0) { throw 'Could not create the environment. Check directory permissions and rerun scripts\setup.ps1 -Repair if creation was interrupted.' }
    }

    & $python -I -m pip --disable-pip-version-check install -r (Join-Path $root 'requirements.txt')
    if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed. Check Python compatibility and access to PyPI or your configured package mirror, then rerun setup.' }
    if ((Get-PrototypeDependencyState $python $root) -ne 'ready') {
        throw 'Dependency checks failed. Review your package mirror and rerun setup. Use -Repair for a broken environment.'
    }
    Write-Host 'Setup complete. Pinned dependencies and dependency consistency verified.'
}
finally {
    if ($locked) { $setupMutex.ReleaseMutex() }
    $setupMutex.Dispose()
}
