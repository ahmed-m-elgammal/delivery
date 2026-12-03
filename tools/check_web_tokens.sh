#!/usr/bin/env bash
# Dashboard gate (AGENTS.md rule 2 applied to web/): no hardcoded size or color
# in a stylesheet, and the generated color file must match the brand source.
# Values live in web/src/theme/tokens.css and web/src/theme/colors.generated.css.
# Media queries are the one exception, because a media condition cannot read a
# custom property; those lines carry a comment naming the token they mirror.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

HITS=$(grep -rnE '[0-9]+(\.[0-9]+)?(px|em|rem)|rgba?\(' web/src --include='*.css' \
  | grep -v 'web/src/theme/tokens.css' \
  | grep -v 'web/src/theme/colors.generated.css' \
  | grep -vE 'max-width: (899|1119|719)px' || true)
if [ -n "$HITS" ]; then
  echo "HARDCODED SIZE OR COLOR in a web stylesheet (use a token from web/src/theme):"
  printf '%s\n' "$HITS"
  exit 1
fi

# No Arabic text hardcoded in a component: every user-visible string comes from
# web/src/i18n (AGENTS.md rule 2).
TEXT_HITS=$(grep -rn '[ءآأإئؤبتثجحخدذرزسشصضطظعغفقكلمنهوىي]' \
  web/src/components web/src/features/*/presentation --include='*.tsx' \
  | grep -v '·' || true)
if [ -n "$TEXT_HITS" ]; then
  echo "HARDCODED UI TEXT in a component (add it to web/src/i18n/ar.ts and en.ts):"
  printf '%s\n' "$TEXT_HITS"
  exit 1
fi

node web/scripts/build-tokens.mjs >/dev/null
if ! git diff --quiet -- web/src/theme/colors.generated.css; then
  echo "web/src/theme/colors.generated.css is stale: run node web/scripts/build-tokens.mjs"
  exit 1
fi

echo "web token check OK"
