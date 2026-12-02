# Scan core/ for ADR-001 forbidden patterns (tools/core-forbidden.txt).
# Whole-line comments and lines containing "# core-allow:" are skipped.
# Prints file:line for each hit; exit code 1 on any violation.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    $rules = Get-Content "tools/core-forbidden.txt" | Where-Object { $_ -and -not $_.StartsWith("#") } | ForEach-Object {
        $name, $pattern = $_ -split "`t", 2
        [pscustomobject]@{ Name = $name; Regex = [regex]$pattern }
    }

    $hits = 0
    if (Test-Path "core") {
        foreach ($file in Get-ChildItem "core" -Recurse -Filter *.gd) {
            $rel = (Resolve-Path -Relative $file.FullName).Replace('\', '/').TrimStart('./')
            $n = 0
            foreach ($line in Get-Content $file.FullName) {
                $n++
                if ($line -match '^\s*#' -or $line.Contains("# core-allow:")) { continue }
                foreach ($rule in $rules) {
                    if ($rule.Regex.IsMatch($line)) {
                        Write-Host "${rel}:${n}: [$($rule.Name)] $($line.Trim())"
                        $hits++
                    }
                }
            }
        }
    }

    if ($hits -gt 0) {
        Write-Host "check-core: $hits violation(s). See docs/adr/ADR-001-core-determinism.md"
        exit 1
    }
    Write-Host "check-core: OK"
    exit 0
} finally {
    Pop-Location
}
