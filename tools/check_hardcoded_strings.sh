#!/usr/bin/env bash
# Fail on user-visible string literals and hardcoded colors in widgets
# (AGENTS.md rule 2). Heuristics:
#  - Text('...') / Text("...") with letters in the literal, outside l10n
#    (includes interpolations that embed literal words, e.g. 'Total: $x')
#  - string literals with letters passed to label/title/hintText/helperText/
#    tooltip/semanticsLabel/message named parameters
#  - quoted literals containing a SPACE that are returned, concatenated or
#    assigned in lib code (helper-returned copy the two checks above miss)
#  - .toString() inside an l10n call, and direct interpolation of
#    money-named variables ('$fee EGP'): numbers must reach the user via
#    AppNumberFormat, never raw
#  - Color(0x...) outside core theme tokens
# Sanctioned composition points (pre-formatted strings) are allowlisted in
# tools/string_gate_allowlist.txt as "path|line-regex" per line.
# Generated files are excluded via tools/generated_paths.txt.
set -euo pipefail
LETTERS="[A-Za-z$(printf '\300')-$(printf '\377')]"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
ALLOWLIST="$ROOT/tools/string_gate_allowlist.txt"
FAILED=0
DART_FILES=$(git ls-files 'packages/*/lib/*.dart' 'app/lib/*.dart' \
  | grep -v '_localizations' | grep -v '\.g\.dart$' || true)
PARAMS='(label|title|hintText|helperText|tooltip|semanticsLabel|message)'
TEXT_PAT="Text\\(\\s*'[^']*${LETTERS}[^']*'\\s*[),]|Text\\(\\s*\"[^\"]*${LETTERS}[^\"]*\"\\s*[),]"
PARAM_PAT="${PARAMS}:\\s*'[^']*${LETTERS}[^']*'|${PARAMS}:\\s*\"[^\"]*${LETTERS}[^\"]*\""
HELPER_PAT="return\\s+('[^']*${LETTERS}[^']* [^']*'|\"[^\"]*${LETTERS}[^\"]* [^\"]*\")|'[^']*${LETTERS}[^']* [^']*'\\s*\\+|\\+\\s*'[^']*${LETTERS}[^']* [^']*'"
L10N_RAW_PAT='l10n\.\w+\([^)]*\.toString\(\)'
MONEY_PAT="\\\$\\{?[A-Za-z_]*([Ff]ee|[Pp]rice|[Tt]otal|[Aa]mount|[Cc]ost)[A-Za-z]*\\}?"
MONEY_LIT="'[^']*${MONEY_PAT}|\"[^\"]*${MONEY_PAT}"
# A9: money amount and currency label interpolated as separate expressions in
# one string, e.g. '${AppNumberFormat.egpFromPiasters(x, lang)} ${l10n.currencyEgp}'
CURRENCY_CAT='(\$\{[^}]*\}[[:space:]]*\$\{[^}]*[Cc]urrency[^}]*\}|\$\{[^}]*[Cc]urrency[^}]*\}[[:space:]]*\$\{[^}]*)'

# hits EXCLUDING allowlisted lines: gw <pattern> <file>
gw() {
  local pat="$1" file="$2" hits res
  hits=$(grep -nE "$pat" "$file" || true)
  if [ -n "$hits" ] && [ -f "$ALLOWLIST" ]; then
    res=$(awk -F'|' -v file="$file" '$1==file{print $2}' "$ALLOWLIST" | paste -sd'|' -)
    if [ -n "$res" ]; then
      hits=$(printf '%s\n' "$hits" | grep -vE "$res" || true)
    fi
  fi
  [ -z "$hits" ] && return 1
  printf '%s\n' "$hits"
  return 0
}

for f in $DART_FILES; do
  if grep -nE "$TEXT_PAT" "$f"; then
    echo "HARDCODED STRING in $f (use AppLocalizations)"
    FAILED=1
  fi
  if grep -nE "$PARAM_PAT" "$f"; then
    echo "HARDCODED PARAM STRING in $f (use AppLocalizations)"
    FAILED=1
  fi
  if gw "$HELPER_PAT" "$f"; then
    echo "HARDCODED HELPER STRING in $f (use AppLocalizations)"
    FAILED=1
  fi
  if gw "$L10N_RAW_PAT" "$f"; then
    echo "RAW toString() INTO L10N PLACEHOLDER in $f (format via AppNumberFormat)"
    FAILED=1
  fi
  if gw "$MONEY_LIT" "$f"; then
    echo "RAW MONEY INTERPOLATION in $f (format via AppNumberFormat)"
    FAILED=1
  fi
  if gw "$CURRENCY_CAT" "$f"; then
    echo "HAND-ASSEMBLED MONEY+CURRENCY in $f (use the moneyAmount l10n pattern)"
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
