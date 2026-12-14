# Build the distribution ZIP from an explicit file list and write its SHA-256 checksum.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
$name = 'ai-knowledge-worker-prototype.zip'
$zipPath = Join-Path $dist $name
$pending = Join-Path $dist ([IO.Path]::GetRandomFileName())

$files = @(
    'README.md', 'TESTING.md', 'FEEDBACK.md', 'VALIDATION_REPORT.md', 'SECURITY.md',
    'LICENSE', 'NOTICE',
    'start.ps1', 'scripts/onboarding.ps1', 'scripts/preflight.ps1', 'scripts/serve_interactive.py',
    'requirements.txt', 'config.example.json',
    'app/__init__.py', 'app/config.py', 'app/inference.py', 'app/server.py',
    'app/data/operations_report.md', 'app/data/regional_sales.csv',
    'app/static/app.js', 'app/static/style.css', 'app/templates/index.html',
    'le-scripts/ai_knowledge_worker_hosted.cs', 'le-scripts/ai_knowledge_worker_local.cs',
    'scripts/setup.ps1', 'scripts/test.ps1', 'scripts/launch-app.ps1',
    'scripts/run-hosted.ps1', 'scripts/run-local.ps1', 'scripts/run-mock.ps1',
    'tests/test_app.py', 'tests/test_inference.py', 'tests/test-onboarding.ps1'
)

New-Item -ItemType Directory -Path $dist -Force | Out-Null
try {
    $archive = [IO.Compression.ZipFile]::Open($pending, 'Create')
    try {
        foreach ($file in $files) {
            $source = Join-Path $root $file
            if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
                throw "Missing distribution file $file"
            }
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $source, $file) | Out-Null
        }
    }
    finally {
        $archive.Dispose()
    }
    Move-Item -LiteralPath $pending -Destination $zipPath -Force
    $hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
    "$hash  $name" | Set-Content -LiteralPath "$zipPath.sha256" -Encoding ascii
    Write-Host "Package created at $zipPath"
    Write-Host "SHA-256 $hash"
}
finally {
    if (Test-Path -LiteralPath $pending) { Remove-Item -LiteralPath $pending -Force }
}
