# Check prerequisites without installing software, starting services, or requesting inference.
[CmdletBinding()]
param(
    [ValidateSet('hosted', 'mock', 'local', 'environment')][string]$Mode = 'environment',
    [string]$EndpointUrl,
    [string]$Model,
    [int]$TimeoutSeconds = 0,
    [string]$CaBundlePath,
    [switch]$Json,
    [switch]$AsObject
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'onboarding.ps1')
$root = Split-Path -Parent $PSScriptRoot
$Mode = $Mode.ToLowerInvariant()
$checks = [Collections.Generic.List[object]]::new()
function Add-Check {
    param([string]$Id, [string]$Status, [string]$Message)
    $checks.Add([pscustomobject]@{ id = $Id; status = $Status; message = $Message })
}

$os = try { [Environment]::OSVersion } catch { $null }
$psVersion = $PSVersionTable['PSVersion']
$isWindowsHost = $os -and $os.Platform -eq [PlatformID]::Win32NT
if ($isWindowsHost) { Add-Check windows PASS 'Windows detected.' }
else { Add-Check windows FAIL 'Run on the Windows test desktop or VM.' }

if ($psVersion -ge [version]'5.1') {
    Add-Check powershell PASS 'PowerShell 5.1 or later detected.'
}
else { Add-Check powershell FAIL 'Use Windows PowerShell 5.1 or PowerShell 7 on Windows.' }

$required = @('start.ps1', 'requirements.txt', 'app/__init__.py', 'app/server.py', 'app/config.py',
    'app/inference.py', 'app/data/operations_report.md', 'app/data/regional_sales.csv',
    'app/templates/index.html', 'app/static/app.js', 'app/static/style.css', 'scripts/setup.ps1',
    'scripts/launch-app.ps1', 'scripts/serve_interactive.py')
if ($Mode -ne 'environment') { $required += "scripts/run-$Mode.ps1" }
if ($Mode -in 'hosted', 'local') { $required += "le-scripts/ai_knowledge_worker_$Mode.cs" }
$missing = @($required | Where-Object { !(Test-Path -LiteralPath (Join-Path $root $_) -PathType Leaf) })
if ($missing.Count) {
    Add-Check files FAIL ('Extract the complete ZIP again. Missing files: ' + ($missing -join ', '))
}
else { Add-Check files PASS 'Required prototype files are present.' }

$python = Get-Command python -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$pythonVersion = Get-PythonVersion $python.Source $root
$venvPath = Join-Path $root '.venv'
$venvPython = Join-Path $venvPath 'Scripts\python.exe'
$venvVersion = Get-PythonVersion $venvPython $root -RequireVenv
$venvValid = $venvVersion -ge $minimumPython -and (Test-Path -LiteralPath (Join-Path $venvPath 'pyvenv.cfg') -PathType Leaf)
if ($pythonVersion -ge $minimumPython) { Add-Check python PASS "Python $pythonVersion is available on PATH." }
elseif ($venvValid) {
    Add-Check python WARNING 'The existing environment works. Install Python 3.11+ on PATH before recreating it. https://www.python.org/downloads/windows/'
}
else {
    Add-Check python FAIL 'Install an approved Python 3.11+ and make python.exe available on PATH. If python opens the Store, correct the Windows app alias or PATH. https://www.python.org/downloads/windows/'
}

$edge = if ($isWindowsHost) { Find-Edge }
if ($edge) { Add-Check edge PASS 'Microsoft Edge was found.' }
elseif ($Mode -eq 'mock') {
    Add-Check edge WARNING 'Microsoft Edge is unavailable. Use another browser for the mock demo, or install Edge before a Login Enterprise run. https://www.microsoft.com/edge/download'
}
else {
    Add-Check edge FAIL 'Install Microsoft Edge on the target. https://www.microsoft.com/edge/download'
}

$dependencies = 'not_checked'
if ($venvValid) {
    Add-Check venv PASS "The Python $venvVersion virtual environment runs."
    if (!$missing.Count) { $dependencies = Get-PrototypeDependencyState $venvPython $root }
}
elseif (Test-Path -LiteralPath $venvPath) {
    Add-Check venv FAIL 'The virtual environment is incomplete or unsupported. Run scripts\setup.ps1 -Repair.'
    $dependencies = 'broken'
}
else {
    Add-Check venv FAIL 'No virtual environment was found. Run scripts\setup.ps1.'
    $dependencies = 'missing'
}
switch ($dependencies) {
    ready { Add-Check dependencies PASS 'Pinned packages, application imports, and pip check passed.' }
    not_checked { Add-Check dependencies 'NOT APPLICABLE' 'Restore missing files before checking packages.' }
    broken { Add-Check dependencies FAIL 'Run scripts\setup.ps1 -Repair to recreate the broken environment.' }
    inconsistent { Add-Check dependencies FAIL 'Run scripts\setup.ps1 -Repair to recreate an environment with consistent dependencies.' }
    default { Add-Check dependencies FAIL 'Run scripts\setup.ps1 to install or reconcile the pinned packages.' }
}

$port = $prototypePorts[$Mode]
$healthy = $false
if (!$port) {
    Add-Check port 'NOT APPLICABLE' 'Select hosted, mock, or local to check its fixed app port.'
    Add-Check instance 'NOT APPLICABLE' 'No app port selected.'
}
elseif (Test-PrototypePort $port) {
    Add-Check port PASS "App port $port is available."
    Add-Check instance 'NOT APPLICABLE' 'No prototype is listening on this port.'
}
else {
    $health = Read-LoopbackJson "http://127.0.0.1:$port/api/health"
    $healthy = $health.status -eq 'ok' -and $health.config.provider -eq $Mode
    $remediation = 'Identify the process using the port before starting another instance.'
    if ($health.status -eq 'ok' -and $health.config.provider -in 'hosted', 'mock', 'local') {
        $remediation = 'A prototype is already responding. Use its console to stop it before starting another.'
        if ($healthy) { Add-Check instance PASS 'An existing prototype reports healthy for the selected mode.' }
        else { Add-Check instance WARNING 'An existing prototype reports a different mode.' }
    }
    else { Add-Check instance WARNING 'No expected prototype health response was found.' }
    Add-Check port FAIL "App port $port is unavailable. $remediation"
}

if ($Mode -eq 'hosted') {
    if ($TimeoutSeconds -eq 0 -and !$PSBoundParameters.ContainsKey('TimeoutSeconds')) { $TimeoutSeconds = 60 }
    $uri = $null
    if (!$EndpointUrl -and !$Model -and !$CaBundlePath) {
        Add-Check hosted_configuration WARNING 'Supply -EndpointUrl and -Model to validate hosted configuration. No endpoint was contacted.'
    }
    elseif (
        ![uri]::TryCreate($EndpointUrl, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https' -or
        !$uri.Host -or $uri.Port -eq 0 -or $EndpointUrl -match '[\s\\?#]' -or
        $uri.Authority -match '@' -or $EndpointUrl -match '^https://[^/]*@' -or
        [string]::IsNullOrWhiteSpace($Model) -or $TimeoutSeconds -lt 1 -or $TimeoutSeconds -gt 120
    ) {
        Add-Check hosted_configuration FAIL 'Use an HTTPS API base URL without credentials, query, or fragment. Supply a model ID and a timeout of 1 to 120 seconds.'
    }
    else {
        Add-Check hosted_configuration PASS 'Hosted URL, model and timeout format look valid. No endpoint was contacted.'
    }
    if ($CaBundlePath) {
        if (!(Test-Path -LiteralPath $CaBundlePath -PathType Leaf)) {
            Add-Check certificate FAIL 'Select a readable PEM CA bundle file, or leave the override empty.'
        }
        else {
            $caPython = if ($venvValid) { $venvPython } else { $python.Source }
            try {
                $path = (Resolve-Path -LiteralPath $CaBundlePath).ProviderPath
                $validCa = $caPython -and (Invoke-PythonProbe $caPython '-c "import os, ssl; ssl.create_default_context(cafile=os.environ[''PROTOTYPE_PREFLIGHT_CA'']); print(''ok'')"' $root @{ PROTOTYPE_PREFLIGHT_CA = $path }) -eq 'ok'
            }
            catch { $validCa = $false }
            if ($validCa) { Add-Check certificate PASS 'Python can load the PEM trust bundle.' }
            else { Add-Check certificate FAIL 'Verify the file is readable and contains PEM CA certificates accepted by Python.' }
        }
    }
    else { Add-Check certificate 'NOT APPLICABLE' 'Using the hosted launcher default certificate verification.' }
}
else {
    Add-Check hosted_configuration 'NOT APPLICABLE' 'Hosted inference was not selected.'
    Add-Check certificate 'NOT APPLICABLE' 'Hosted inference was not selected.'
}

if ($Mode -eq 'local') {
    if ([string]::IsNullOrWhiteSpace($Model)) { $Model = 'llama3.2:1b' }
    if ($TimeoutSeconds -eq 0 -and !$PSBoundParameters.ContainsKey('TimeoutSeconds')) { $TimeoutSeconds = 120 }
    $localConfigValid = $TimeoutSeconds -ge 1 -and $TimeoutSeconds -le 120 -and $Model -notmatch '(?i)(-cloud|:cloud)$'
    if ($localConfigValid) { Add-Check local_configuration PASS 'The model and timeout format look valid.' }
    else { Add-Check local_configuration FAIL 'Choose a local model without a cloud tag and a timeout of 1 to 120 seconds.' }
    $ollama = Get-Command ollama -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$ollama -and $env:LOCALAPPDATA) {
        $ollama = Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe') -PathType Leaf
    }
    if ($ollama) { Add-Check ollama_cli PASS 'Ollama executable found.' }
    else { Add-Check ollama_cli WARNING 'Ollama executable not found. Install Ollama on the target if you intend to use local mode. https://docs.ollama.com/windows' }
    $tags = Read-LoopbackJson 'http://127.0.0.1:11434/api/tags'
    if (!$tags -or $tags.PSObject.Properties.Name -notcontains 'models') {
        Add-Check ollama_server FAIL 'Start Ollama on loopback port 11434 with cloud features disabled. See the README local setup.'
        Add-Check ollama_model 'NOT APPLICABLE' 'The local model list is unavailable.'
    }
    else {
        Add-Check ollama_server PASS 'The loopback Ollama model list responded.'
        $modelNames = @($tags.models | ForEach-Object { $_.name; $_.model })
        $requestedTag = if ($Model.Split('/')[-1].Contains(':')) { $Model } else { "${Model}:latest" }
        if ($modelNames -ccontains $Model -or $modelNames -ccontains $requestedTag) {
            Add-Check ollama_model PASS 'The selected model appears in the local model list.'
        }
        else { Add-Check ollama_model FAIL 'Select an installed model, or provision an approved local model using the README instructions.' }
    }
    Add-Check local_only WARNING 'Confirm cloud features are disabled in the Ollama server log and verify placement separately. Loopback alone cannot prove local inference.'
}
else {
    foreach ($id in 'local_configuration', 'ollama_cli', 'ollama_server', 'ollama_model', 'local_only') {
        Add-Check $id 'NOT APPLICABLE' 'Local inference was not selected.'
    }
}

$readiness = [ordered]@{
    environment = !@($checks | Where-Object { $_.id -in 'windows','powershell','python','edge','files' -and $_.status -eq 'FAIL' }).Count
    dependencies = $dependencies
    application = if ($healthy) { 'healthy' } else { 'not_verified' }
    inference = if ($Mode -eq 'mock') { 'not_applicable' } else { 'not_tested' }
    loginEnterprise = 'verify_separately'
}
$exitCode = 0
if (@($checks | Where-Object status -eq 'FAIL').Count) { $exitCode = 1 }
elseif (@($checks | Where-Object status -eq 'WARNING').Count) { $exitCode = 2 }
$result = [pscustomobject]@{
    prototypeVersion = $prototypeVersion
    windowsVersion = if ($os -and $os.Version) { [string]$os.Version } else { $null }
    architecture = if ($isWindowsHost) { Get-WindowsArchitecture } else { 'Unknown' }
    powershellVersion = if ($psVersion) { [string]$psVersion } else { $null }
    pythonVersion = if ($pythonVersion) { [string]$pythonVersion } else { $null }
    virtualPythonVersion = if ($venvVersion) { [string]$venvVersion } else { $null }
    mode = $Mode
    port = $port
    readiness = $readiness
    checks = $checks.ToArray()
    exitCode = $exitCode
}

if ($AsObject) { return $result }
if ($Json) { $result | ConvertTo-Json -Depth 5 }
else {
    Write-Host "Prototype $prototypeVersion preflight ($Mode)"
    foreach ($check in $result.checks) { Write-Host "[$($check.status)] $($check.id): $($check.message)" }
    Write-Host 'Verify inference separately if desired. Verify Login Enterprise workload execution in the appliance.'
}
exit $exitCode
