$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$FrontendRoot = Join-Path $RepoRoot "frontend"

Push-Location $FrontendRoot
try {
    flutter pub get
    flutter build web
} finally {
    Pop-Location
}