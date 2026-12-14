# Start Ollama separately with cloud features disabled and a model installed on this VM.
param(
    [string]$Model = 'llama3.2:1b',
    [string]$EndpointUrl = 'http://localhost:11434/v1',
    [int]$TimeoutSeconds = 120,
    [switch]$Interactive,
    [string]$EdgePath
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'launch-app.ps1')

Start-PrototypeApp -Root (Split-Path -Parent $PSScriptRoot) -Interactive:$Interactive -EdgePath $EdgePath -Settings @{
    AI_PROVIDER = 'local'
    AI_BASE_URL = $EndpointUrl
    AI_MODEL = $Model
    AI_API_KEY = $null
    AI_REQUEST_TIMEOUT = "$TimeoutSeconds"
    AI_CA_BUNDLE = $null
    PORT = '5002'
}
