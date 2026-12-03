#!/usr/bin/env bash
# Fail on user-visible string literals and hardcoded colors in widgets
# (AGENTS.md rule 2). Heuristics:
#  - Text('...') / Text("...") with letters in the literal, outside l10n
#  - Color(0x...) outside core theme tokens
# Generated files are excluded via tools/generated_paths.txt.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
FAILED=0
DART_FILES=$(git ls-files 'packages/*/lib/*.dart' 'app/lib/*.dart' \
  | grep -v 'app_localizations' | grep -v '\.g\.dart$' || true)
for f in $DART_FILES; do
  if grep -nE 'Text\(\s*'"'"'[^'"'"']*[A-Za-zء-ي][^'"'"']*'"'"'\s*[),]|Text\(\s*"[^"]*[A-Za-zء-ي][^"]*"\s*[),]' "$f"; then
    echo "HARDCODED STRING in $f (use AppLocalizations)"
    FAILED=1
  fi
  case "$f" in
    packages/core/lib/src/theme/*) ;;
    *)
      if grep -nE 'Color\(0x' "$f"; then
        echo "HARDCODED COLOR in $f (use theme tokens)"
        FAILED=1
      fi
      ;;
  esac
done
if [ "$FAILED" = 1 ]; then
  exit 1
fi
echo "hardcoded string/color check OK"
