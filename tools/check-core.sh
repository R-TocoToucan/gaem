#!/usr/bin/env bash
# Bash twin of tools/check-core.ps1 (used by CI). Same pattern file, same skip rules.
set -u
cd "$(dirname "$0")/.."

hits=0
[ -d core ] || { echo "check-core: OK"; exit 0; }

while IFS=$'\t' read -r name pattern; do
  [ -z "$name" ] && continue
  case "$name" in \#*) continue ;; esac
  out=$(grep -rnE --include='*.gd' -e "$pattern" core \
    | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' \
    | grep -vF '# core-allow:')
  if [ -n "$out" ]; then
    while IFS= read -r l; do echo "$l  [$name]"; hits=$((hits + 1)); done <<< "$out"
  fi
done < tools/core-forbidden.txt

if [ "$hits" -gt 0 ]; then
  echo "check-core: $hits violation(s). See docs/adr/ADR-001-core-determinism.md"
  exit 1
fi
echo "check-core: OK"
