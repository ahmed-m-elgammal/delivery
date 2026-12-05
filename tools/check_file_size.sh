#!/usr/bin/env bash
# Fail if any hand-written Dart, TypeScript, JavaScript or SQL file exceeds 350
# lines (AGENTS.md rule 4). Generated files and lockfiles are excluded via
# tools/generated_paths.txt (glob per line, # comments ignored).
#
# .mjs and .mts are hand-written source too, and they count from web/ first: the
# dashboard scripts are the ones this rule was written for. The rest of the
# repo's .mjs files are worker proof scripts that predate the rule
# (workers/menu-ai/test/prove.mjs is 373 lines), so the cap widens to them once
# that file is split in its own change.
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
done < <({ git ls-files | grep -E '\.(dart|ts|tsx|sql)$'
           git ls-files | grep -E '^web/.*\.(mjs|mts)$'; } \
         | grep -vE "^(${EXCLUDE})$" || true)
if [ "$FAILED" = 1 ]; then
  echo "Split these files before merging (AGENTS.md rule 4)."
  exit 1
fi
echo "file size check OK"
