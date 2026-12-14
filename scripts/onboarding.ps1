# Shared, read-only probes used by setup and preflight.
$prototypeVersion = '0.1.3'
$minimumPython = [version]'3.11'
$prototypePorts = @{ hosted = 5001; mock = 5000; local = 5002 }

function Get-WindowsArchitecture {
    param([scriptblock]$ReadMachineArchitecture = {
        [Environment]::GetEnvironmentVariable('PROCESSOR_ARCHITECTURE', 'Machine')
    })

    # PSReadLine 2.0 can shadow RuntimeInformation in Windows PowerShell 5.1.
    # Machine scope also avoids labeling Windows with an emulated process architecture.
    try { $architecture = & $ReadMachineArchitecture }
    catch { return 'Unknown' }
    switch ($architecture) {
        ARM64 { return 'Arm64' }
        AMD64 { return 'X64' }
        x86 { return 'X86' }
        ARM { return 'Arm' }
        default { return 'Unknown' }
    }
}

function Invoke-PythonProbe {
    param([string]$Python, [string]$Arguments, [string]$Root, [hashtable]$Environment = @{})

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo.FileName = $Python
    $process.StartInfo.Arguments = "-I -B $Arguments"
    $process.StartInfo.WorkingDirectory = $Root
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.CreateNoWindow = $true
    $process.StartInfo.RedirectStandardOutput = $true
    $process.StartInfo.RedirectStandardError = $true
    foreach ($name in $Environment.Keys) { $process.StartInfo.EnvironmentVariables[$name] = $Environment[$name] }
    try {
        if (!$process.Start()) { return }
        $output = $process.StandardOutput.ReadToEndAsync()
        $null = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(10000)) {
            $process.Kill()
            return
        }
        if ($process.ExitCode -eq 0 -and $output.Wait(1000)) {
            return $output.Result.Trim()
        }
    }
    catch {
        # Probe output and exceptions can include environment-specific paths.
        return
    }
    finally {
        $process.Dispose()
    }
}

function Get-PythonVersion {
    param([string]$Python, [string]$Root, [switch]$RequireVenv)

    if (!$Python -or !(Test-Path -LiteralPath $Python -PathType Leaf)) { return }
    $probe = "import sys; print('.'.join(map(str,sys.version_info[:3])))"
    if ($RequireVenv) {
        $probe = "import sys; sys.exit(1) if sys.prefix == sys.base_prefix else print('.'.join(map(str,sys.version_info[:3])))"
    }
    $result = Invoke-PythonProbe $Python ('-c "{0}"' -f $probe) $Root
    if ($result -match '^\d+\.\d+\.\d+$') { return [version]$result }
}

function Get-PrototypeDependencyState {
    param([string]$Python, [string]$Root)

    if ((Invoke-PythonProbe $Python '-m pip --version' $Root) -notmatch '^pip ') { return 'broken' }
    $pins = 'import importlib.metadata as m, pathlib, sys; pins = [line.split(''=='', 1) for line in pathlib.Path(''requirements.txt'').read_text().splitlines() if line.strip()]; sys.exit(1) if any(m.version(name) != version for name, version in pins) else print(''ok'')'
    if ((Invoke-PythonProbe $Python ('-c "{0}"' -f $pins) $Root) -ne 'ok') { return 'missing_or_different' }
    if (!(Invoke-PythonProbe $Python '-m pip --disable-pip-version-check check' $Root)) { return 'inconsistent' }
    if ((Invoke-PythonProbe $Python '-c "import flask, httpx, openai, pytest; print(''ok'')"' $Root) -ne 'ok') { return 'broken' }
    return 'ready'
}

function Find-Edge {
    $command = Get-Command msedge.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    $registry = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe'
    )
    foreach ($key in $registry) {
        $entry = Get-Item -LiteralPath $key -ErrorAction SilentlyContinue
        if ($entry) {
            $path = $entry.GetValue('')
            if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) { return $path }
        }
    }
    foreach ($directory in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA)) {
        if (!$directory) { continue }
        $path = Join-Path $directory 'Microsoft\Edge\Application\msedge.exe'
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
}

function Read-LoopbackJson {
    param([uri]$Uri)

    # Used only for known loopback routes. Do not send credentials, proxy, or follow redirects.
    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.UseProxy = $false
    $handler.AllowAutoRedirect = $false
    $client = New-Object System.Net.Http.HttpClient($handler)
    try {
        $client.Timeout = [TimeSpan]::FromSeconds(3)
        $client.MaxResponseContentBufferSize = 1048576
        $body = $client.GetStringAsync($Uri).GetAwaiter().GetResult()
        return ConvertFrom-Json -InputObject $body -ErrorAction Stop
    }
    catch {
        return
    }
    finally {
        $client.Dispose()
    }
}

function Test-PrototypePort {
    param([int]$Port)

    $listener = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Loopback, $Port)
    try {
        $listener.ExclusiveAddressUse = $true
        $listener.Start()
        return $true
    }
    catch [Net.Sockets.SocketException] {
        return $false
    }
    finally {
        $listener.Stop()
    }
}
