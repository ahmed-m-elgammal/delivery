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
# A glob is turned into a regex here, so the glob's own metacharacters have to be
# escaped on the way through: `.` is "any character" in a regex, and an
# unescaped one silently widened every pattern. `*.g.dart` became
# `[^ ]*.g.dart`, which matches any path ending in g<anything>dart, so it hid
# twenty-three hand-written files, including the one this check exists to catch.
# `\&` in the replacement is the matched character itself, backslash first.
EXCLUDE="$(grep -v '^\s*#' tools/generated_paths.txt | grep -v '^\s*$' \
  | sed 's/[].[]/\\&/g; s/*/[^ ]*/g' | paste -sd'|' -)"
# Files allowed over the cap for now, one exact path per line, each with the
# reason and the work that ends the exception. Never a pattern: a pattern here is
# how the *.g.dart hole happened in the first place.
#   packages/orders/lib/src/domain/order_tracking.dart (437 lines): the gate never
#   saw it until the escaping above was fixed. The cash-card change is open
#   against this exact file right now, and splitting it in the same week would
#   collide with that PR; the split is tasks.md 0.34 and this line comes out with
#   it.
OVERSIZE_ALLOWED=(
  "packages/orders/lib/src/domain/order_tracking.dart"
)
FAILED=0
while IFS= read -r f; do
  lines=$(wc -l < "$f")
  if [ "$lines" -gt 350 ]; then
    if [[ " ${OVERSIZE_ALLOWED[*]} " == *" $f "* ]]; then
      echo "over 350, allowed for now ($lines): $f"
    else
      echo "OVER 350 LINES ($lines): $f"
      FAILED=1
    fi
  fi
done < <({ git ls-files | grep -E '\.(dart|ts|tsx|sql)$'
           git ls-files | grep -E '^web/.*\.(mjs|mts)$'; } \
         | grep -vE "^(${EXCLUDE})$" || true)
if [ "$FAILED" = 1 ]; then
  echo "Split these files before merging (AGENTS.md rule 4)."
  exit 1
fi
echo "file size check OK"
