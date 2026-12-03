# Run GUT tests headless. Usage:
#   tools/test.ps1                                  all tests
#   tools/test.ps1 -File tests/unit/test_rng.gd     one file
#   tools/test.ps1 -Dir tests/unit                  one folder
#   add -Full to print the whole GUT output
# Exit code is GUT's (0 pass, 1 fail).
# Output is kept short to save agent tokens: one line on success, the failure summary on failure.
# The full output is always written to logs/test.log.
param(
    [string]$File = "",
    [string]$Dir = "",
    [switch]$Full
)

$ErrorActionPreference = "Stop"

if (-not $env:GODOT -or -not (Test-Path $env:GODOT)) {
    Write-Host "GODOT environment variable is not set (or the path is wrong)."
    Write-Host "Set it to the Godot console exe, then reopen the terminal:"
    Write-Host '  [Environment]::SetEnvironmentVariable("GODOT", "C:\path\to\Godot_v4.7.2-stable_win64_console.exe", "User")'
    exit 2
}

$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    # Re-import when Godot's class cache is missing, older than a .gd file, or lacks a class_name.
    # (A fresh clone, or a pull that added new classes, would otherwise fail with unknown class errors.)
    $cache = ".godot/global_script_class_cache.cfg"
    $needImport = -not (Test-Path $cache)
    if (-not $needImport) {
        $cacheTime = (Get-Item $cache).LastWriteTime
        $cacheText = Get-Content $cache -Raw
        $scripts = Get-ChildItem -Path core, app, presentation, tests, addons -Recurse -Filter *.gd -ErrorAction SilentlyContinue
        foreach ($script in $scripts) {
            $m = Select-String -Path $script.FullName -Pattern '^\s*class_name\s+(\w+)' | Select-Object -First 1
            if ($m -and -not $cacheText.Contains('&"' + $m.Matches[0].Groups[1].Value + '"')) { $needImport = $true; break }
            if ($script.LastWriteTime -gt $cacheTime) { $needImport = $true; break }
        }
    }
    if ($needImport) {
        Write-Host "Class cache missing or stale; importing project once..."
        & $env:GODOT --headless --path . --import | Out-Null
        if (Test-Path $cache) { (Get-Item $cache).LastWriteTime = Get-Date }
    }

    $gutArgs = @("--headless", "--path", ".", "-s", "res://addons/gut/gut_cmdln.gd", "-gexit", "-gdisable_colors")
    if ($File -or $Dir) {
        # Skip .gutconfig.json so only the requested target runs.
        $gutArgs += "-gconfig="
    }
    if ($File) {
        $gutArgs += "-gtest=res://$($File.Replace('\', '/'))"
    } elseif ($Dir) {
        $gutArgs += "-gdir=res://$($Dir.Replace('\', '/'))"
        $gutArgs += "-ginclude_subdirs"
    }

    New-Item -ItemType Directory -Force -Path logs | Out-Null
    $log = "logs/test.log"
    # Godot writes UTF-8 and uses stderr for engine errors. Read it as UTF-8, and do not let
    # PowerShell 5.1 turn stderr lines into terminating errors.
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $ErrorActionPreference = "Continue"
    $lines = @(& $env:GODOT @gutArgs 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    [System.IO.File]::WriteAllLines((Join-Path $root $log), [string[]]$lines)

    if ($Full) {
        $lines | ForEach-Object { Write-Host $_ }
    } elseif ($code -eq 0) {
        $total = ($lines | Select-String -Pattern '^Tests\s+(\d+)' | Select-Object -Last 1)
        $count = if ($total) { $total.Matches[0].Groups[1].Value } else { "?" }
        Write-Host "PASS: $count tests (full output: $log)"
    } else {
        $start = -1
        for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '= Run Summary') { $start = $i } }
        if ($start -ge 0) {
            $lines[$start..($lines.Count - 1)] | Where-Object { $_.Trim() -ne "" } | ForEach-Object { Write-Host $_ }
        } else {
            # No summary (e.g. a parse error stopped GUT): show the error lines and the tail.
            $lines | Select-String -Pattern 'Parse Error|SCRIPT ERROR|^ERROR' | Select-Object -First 20 | ForEach-Object { Write-Host $_.Line }
            Write-Host "--- last lines ---"
            $lines | Select-Object -Last 15 | ForEach-Object { Write-Host $_ }
        }
        Write-Host "FAIL (exit $code). Full output: $log"
    }
    exit $code
} finally {
    Pop-Location
}
