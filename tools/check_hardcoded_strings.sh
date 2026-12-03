#!/usr/bin/env bash
# Fail on user-visible string literals and hardcoded colors in widgets
# (AGENTS.md rule 2). Heuristics:
#  - Text('...') / Text("...") with letters in the literal, outside l10n
#    (includes interpolations that embed literal words, e.g. 'Total: $x')
#  - string literals with letters passed to label/title/hintText/helperText/
#    tooltip/semanticsLabel/message named parameters
#  - Color(0x...) outside core theme tokens
# Generated files are excluded via tools/generated_paths.txt.
set -euo pipefail
# Letter class for the literal checks below: Latin letters or any UTF-8
# leading/continuation byte (raw bytes C0-FF, covers Arabic). A multibyte
# character range breaks grep under the C locale (CI default), so the
# class is built from raw bytes via printf.
LETTERS="[A-Za-z$(printf '\300')-$(printf '\377')]"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
FAILED=0
DART_FILES=$(git ls-files 'packages/*/lib/*.dart' 'app/lib/*.dart' \
  | grep -v 'app_localizations' | grep -v '\.g\.dart$' || true)
PARAMS='(label|title|hintText|helperText|tooltip|semanticsLabel|message)'
TEXT_PAT="Text\\(\\s*'[^']*${LETTERS}[^']*'\\s*[),]|Text\\(\\s*\"[^\"]*${LETTERS}[^\"]*\"\\s*[),]"
PARAM_PAT="${PARAMS}:\\s*'[^']*${LETTERS}[^']*'|${PARAMS}:\\s*\"[^\"]*${LETTERS}[^\"]*\""
for f in $DART_FILES; do
  if grep -nE "$TEXT_PAT" "$f"; then
    echo "HARDCODED STRING in $f (use AppLocalizations)"
    FAILED=1
  fi
  if grep -nE "$PARAM_PAT" "$f"; then
    echo "HARDCODED PARAM STRING in $f (use AppLocalizations)"
    FAILED=1
  fi
  case "$f" in
    packages/core/lib/src/theme/*) ;;
    *)
      if grep -nE '(width|height|size|strokeWidth|minHeight|minWidth|maxWidth|maxHeight|fontSize|elevation|thickness|iconSize):\s*[0-9]|Duration\(' "$f"; then
        echo "HARDCODED SIZE/DURATION in $f (use AppSize, AppIconSize, AppDuration tokens)"
        FAILED=1
      fi
      ;;
  esac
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
