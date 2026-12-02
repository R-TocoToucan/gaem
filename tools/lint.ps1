# gdformat --check + gdlint + check-core over core/, app/, presentation/, tests/.
# -Fix runs gdformat to rewrite files instead of checking.
param([switch]$Fix)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    $targets = @("core", "app", "presentation", "tests") | Where-Object { Test-Path $_ }
    if ($Fix) {
        & gdformat @targets
        exit $LASTEXITCODE
    }
    & gdformat --check @targets
    $fmt = $LASTEXITCODE
    & gdlint @targets
    $lint = $LASTEXITCODE
    & "$PSScriptRoot/check-core.ps1"
    $core = $LASTEXITCODE
    if ($fmt -ne 0 -or $lint -ne 0 -or $core -ne 0) { exit 1 }
    exit 0
} finally {
    Pop-Location
}
