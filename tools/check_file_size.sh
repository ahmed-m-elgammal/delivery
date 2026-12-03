#!/usr/bin/env bash
# Fail if any hand-written Dart, TypeScript or SQL file exceeds 350 lines
# (AGENTS.md rule 4). Generated files and lockfiles are excluded via
# tools/generated_paths.txt (glob per line, # comments ignored).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
EXCLUDE="$(grep -v '^\s*#' tools/generated_paths.txt | grep -v '^\s*$' \
  | sed 's/[].[]/./g; s/*/[^ ]*/g' | paste -sd'|' -)"
FAILED=0
while IFS= read -r f; do
  lines=$(wc -l < "$f")
  if [ "$lines" -gt 350 ]; then
    echo "OVER 350 LINES ($lines): $f"
    FAILED=1
  fi
done < <(git ls-files | grep -E '\.(dart|ts|tsx|sql)$' \
         | grep -vE "^(${EXCLUDE})$" || true)
if [ "$FAILED" = 1 ]; then
  echo "Split these files before merging (AGENTS.md rule 4)."
  exit 1
fi
echo "file size check OK"
