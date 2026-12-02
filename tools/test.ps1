# Run GUT tests headless. Usage:
#   tools/test.ps1                                  all tests
#   tools/test.ps1 -File tests/unit/test_rng.gd     one file
#   tools/test.ps1 -Dir tests/unit                  one folder
# Exit code is GUT's (0 pass, 1 fail).
param(
    [string]$File = "",
    [string]$Dir = ""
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

    $gutArgs = @("--headless", "--path", ".", "-s", "res://addons/gut/gut_cmdln.gd", "-gexit")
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

    & $env:GODOT @gutArgs
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
