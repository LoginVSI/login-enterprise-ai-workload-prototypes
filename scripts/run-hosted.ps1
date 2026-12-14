# Launch the hosted workload against an OpenAI-compatible HTTPS endpoint.
param(
    [Parameter(Mandatory)] [string]$EndpointUrl,
    [Parameter(Mandatory)] [string]$Model,
    [switch]$NoApiKey,
    [int]$TimeoutSeconds = 60,
    [string]$CaBundlePath,
    [switch]$Interactive,
    [string]$EdgePath
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'launch-app.ps1')

$key = $null
if (-not $NoApiKey) {
    $key = $env:AI_API_KEY
    if (-not $key) {
        $secure = Read-Host 'Enter the hosted endpoint API key' -AsSecureString
        $buffer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try {
            $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($buffer)
        }
        finally {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($buffer)
            $secure.Dispose()
        }
    }
}

if ($CaBundlePath) { $CaBundlePath = (Resolve-Path -LiteralPath $CaBundlePath).Path }
Start-PrototypeApp -Root (Split-Path -Parent $PSScriptRoot) -Interactive:$Interactive -EdgePath $EdgePath -Settings @{
    AI_PROVIDER = 'hosted'
    AI_BASE_URL = $EndpointUrl
    AI_MODEL = $Model
    AI_API_KEY = $key
    AI_REQUEST_TIMEOUT = "$TimeoutSeconds"
    AI_CA_BUNDLE = $CaBundlePath
    PORT = '5001'
}
