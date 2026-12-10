# Runs canned responses for demos and application verification.
param([ValidateRange(1, 65535)][int]$Port = 5000)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'launch-app.ps1')

Start-PrototypeApp -Root (Split-Path -Parent $PSScriptRoot) -Settings @{
    AI_PROVIDER = 'mock'
    AI_BASE_URL = $null
    AI_MODEL = 'mock-model'
    AI_API_KEY = $null
    AI_REQUEST_TIMEOUT = '60'
    AI_CA_BUNDLE = $null
    PORT = "$Port"
}
