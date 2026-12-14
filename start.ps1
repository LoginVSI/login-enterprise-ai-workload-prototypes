# Start the prototype on the Windows desktop where the Login Enterprise test session runs.
$ErrorActionPreference = 'Stop'
$scripts = Join-Path $PSScriptRoot 'scripts'
. (Join-Path $scripts 'onboarding.ps1')
$preflight = Join-Path $scripts 'preflight.ps1'
$settingsPath = Join-Path $PSScriptRoot 'config.local.json'

function Show-Checks {
    param($Report)
    foreach ($check in $Report.checks | Where-Object status -ne 'NOT APPLICABLE') {
        Write-Host "[$($check.status)] $($check.message)"
    }
}

function Read-LaunchOptions {
    param([string]$Mode)

    $options = @{}
    $saved = $null
    if ($Mode -eq 'mock') { return $options }
    if (Test-Path -LiteralPath $settingsPath -PathType Leaf) {
        try { $saved = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json }
        catch { Write-Host 'Could not read the saved settings. Enter new settings to continue.' }
    }
    $reuse = $saved.provider -eq $Mode -and (Read-Host 'Reuse the saved settings for this mode? [y/N]') -eq 'y'
    if ($Mode -eq 'hosted') {
        if ($reuse) {
            $options.EndpointUrl = [string]$saved.endpointUrl
            $options.Model = [string]$saved.model
            $options.CaBundlePath = [string]$saved.caBundlePath
        }
        else {
            $options.EndpointUrl = (Read-Host 'OpenAI-compatible HTTPS API base URL (usually ends in /v1)').Trim()
            $options.Model = (Read-Host 'Model or deployment ID').Trim()
            $options.CaBundlePath = (Read-Host 'Optional path to a PEM enterprise CA bundle (Enter to use default trust)').Trim().Trim('"')
        }
        if (!$options.EndpointUrl -or !$options.Model) { throw 'Hosted mode requires an HTTPS base URL and model ID.' }
    }
    else {
        Write-Host 'Start Ollama separately in local-only mode. See https://docs.ollama.com/windows and the README local setup.'
        $options.Model = if ($reuse) { [string]$saved.model } else { (Read-Host 'Installed local model tag [llama3.2:1b]').Trim() }
        if (!$options.Model) { $options.Model = 'llama3.2:1b' }
    }
    $default = if ($Mode -eq 'hosted') { 60 } else { 120 }
    $timeout = if ($reuse) { [string]$saved.timeoutSeconds } else { Read-Host "Inference timeout in seconds [$default]" }
    $seconds = $default
    if ($timeout -and (![int]::TryParse($timeout, [ref]$seconds) -or $seconds -lt 1 -or $seconds -gt 120)) {
        throw 'Enter a whole-number timeout from 1 to 120 seconds.'
    }
    $options.TimeoutSeconds = $seconds
    return $options
}

function Start-SelectedMode {
    param([string]$Mode)

    $options = Read-LaunchOptions $Mode
    $report = & $preflight -Mode $Mode -AsObject @options
    Show-Checks $report
    $blocking = @($report.checks | Where-Object status -eq 'FAIL')
    $setupIssues = @($blocking | Where-Object id -in 'venv', 'dependencies')
    if ($setupIssues.Count -and $setupIssues.Count -eq $blocking.Count) {
        if ((Read-Host 'Run setup now? It may download pinned packages from your configured index [y/N]') -ne 'y') { return }
        $repair = $report.readiness.dependencies -in 'broken', 'inconsistent'
        if ($repair -and (Read-Host 'Back up the current .venv folder and create a new one? [y/N]') -ne 'y') { return }
        try { & (Join-Path $scripts 'setup.ps1') -Repair:$repair }
        catch [System.Management.Automation.PSSecurityException] { throw }
        catch {
            Write-Host 'Setup failed. Verify Python 3.11+ on PATH, write access to this folder, and access to the package index. See the README setup recovery steps.'
            return
        }
        $report = & $preflight -Mode $Mode -AsObject @options
        Show-Checks $report
    }
    if ($report.exitCode -eq 1) { return }

    if ($options.CaBundlePath) { $options.CaBundlePath = (Resolve-Path -LiteralPath $options.CaBundlePath).ProviderPath }
    if ($Mode -ne 'mock' -and (Read-Host 'Save these settings locally? Save only if the URL, model, and path contain no secrets [y/N]') -eq 'y') {
        [ordered]@{
            provider = $Mode
            endpointUrl = $options.EndpointUrl
            model = $options.Model
            timeoutSeconds = $options.TimeoutSeconds
            caBundlePath = $options.CaBundlePath
        } | ConvertTo-Json | Set-Content -LiteralPath $settingsPath -Encoding UTF8
        Write-Host 'Saved settings to config.local.json. API keys are never saved by this launcher.'
    }
    if ($Mode -eq 'hosted') {
        $options.NoApiKey = (Read-Host 'Does this endpoint allow requests without an API key? [y/N]') -eq 'y'
        if (!$options.NoApiKey) { Write-Host 'The hosted launcher uses AI_API_KEY from your environment or prompts for it securely.' }
    }
    $edge = Find-Edge
    if ($edge -and (Read-Host 'Open Microsoft Edge when the app is healthy? [y/N]') -eq 'y') { $options.EdgePath = $edge }
    & (Join-Path $scripts "run-$Mode.ps1") -Interactive @options
}

while ($true) {
    Write-Host ''
    Write-Host "AI Knowledge Worker research prototype $prototypeVersion"
    Write-Host '1. Hosted AI workload (recommended)'
    Write-Host '2. Mock demonstration (no AI endpoint required)'
    Write-Host '3. Local AI workload using Ollama (optional)'
    Write-Host '4. Check environment prerequisites'
    Write-Host '0. Exit'
    $choice = Read-Host 'Select a mode'
    if ($null -eq $choice) { return }
    try {
        switch ($choice) {
            '1' { Start-SelectedMode hosted }
            '2' { Start-SelectedMode mock }
            '3' { Start-SelectedMode local }
            '4' { & $preflight -Mode environment }
            '0' { return }
            default { Write-Host 'Choose 1, 2, 3, 4, or 0.' }
        }
    }
    catch {
        # Avoid rendering raw invocation errors, which may contain input or private paths.
        Write-Host 'Could not complete this operation. If it failed after startup began, rerun the matching preflight and check the package and launcher settings.'
        if ($_.Exception.Message -in 'Hosted mode requires an HTTPS base URL and model ID.', 'Enter a whole-number timeout from 1 to 120 seconds.') {
            Write-Host $_.Exception.Message
        }
        elseif ($_.Exception -is [System.Management.Automation.PSSecurityException]) {
            Write-Host 'Execution policy blocked a script. Consult your administrator and the README troubleshooting section.'
        }
    }
}
