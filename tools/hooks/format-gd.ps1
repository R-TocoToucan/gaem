# PostToolUse hook: run gdformat on the .gd file Claude Code just wrote.
# Reads the hook JSON from stdin. Silent no-op for non-.gd, addons/, or missing gdformat.
$ErrorActionPreference = "SilentlyContinue"
try {
    $payload = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $path = $payload.tool_input.file_path
    if (-not $path -or $path -notmatch '\.gd$') { exit 0 }
    if ($path.Replace('\', '/') -match '/addons/') { exit 0 }
    if (-not (Test-Path $path)) { exit 0 }
    if (-not (Get-Command gdformat -ErrorAction SilentlyContinue)) { exit 0 }
    & gdformat $path *> $null
} catch {
}
exit 0
