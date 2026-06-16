param(
    [string]$HostName = "127.0.0.1",
    [int]$Port = 8000
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$BackendRoot = Join-Path $RepoRoot "backend"
$VenvPython = Join-Path $BackendRoot ".venv\Scripts\python.exe"

if (Test-Path $VenvPython) {
    $Python = $VenvPython
} else {
    $Python = "python"
}

Push-Location $BackendRoot
try {
    $env:PYTHONPATH = Join-Path $BackendRoot "src"
    & $Python -m uvicorn numiit_backend.main:app --reload --host $HostName --port $Port
} finally {
    Pop-Location
}
