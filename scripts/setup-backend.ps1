$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$BackendRoot = Join-Path $RepoRoot "backend"
$VenvRoot = Join-Path $BackendRoot ".venv"
$VenvPython = Join-Path $VenvRoot "Scripts\python.exe"

if (-not (Test-Path $VenvPython)) {
    python -m venv $VenvRoot
}

& $VenvPython -m pip install --upgrade pip
& $VenvPython -m pip install -e $BackendRoot
