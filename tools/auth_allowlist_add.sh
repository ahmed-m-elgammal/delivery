#!/usr/bin/env bash
# One-off: make sure the Supabase Auth redirect allow-list has one URL; add only that.
set -euo pipefail
: "${SUPABASE_ACCESS_TOKEN:?missing}" "${SUPABASE_PROJECT_REF:?missing}"
WANT="https://marketak-dashboard.pages.dev/reset-password/"
api="https://api.supabase.com/v1/projects/${SUPABASE_PROJECT_REF}/config/auth"
cur="$(curl -sS --max-time 30 -H "Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}" "$api" | jq -r '.uri_allow_list // ""')"
echo "== before (one per line)"; echo "$cur" | tr ',' '\n'
if echo "$cur" | tr ',' '\n' | sed 's/^ *//;s/ *$//' | grep -qxF "$WANT"; then echo "already present, no change"; exit 0; fi
new="${cur:+$cur,}$WANT"
code=$(curl -sS --max-time 30 -o /tmp/patch.out -w '%{http_code}' -X PATCH -H "Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}" -H "Content-Type: application/json" "$api" -d "$(jq -n --arg v "$new" '{uri_allow_list:$v}')")
echo "patch status: $code"; [ "$code" -lt 300 ] || { jq -r '.message // empty' /tmp/patch.out; exit 1; }
echo "== after (one per line)"
curl -sS --max-time 30 -H "Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}" "$api" | jq -r '.uri_allow_list' | tr ',' '\n'
