#!/usr/bin/env bash
# Read-only probe of the Supabase auth setup. Prints booleans, status codes,
# the anonymous user id and the redirect host. Never prints a key, token or
# secret. Changes no project setting (the anonymous sign-in creates one
# anonymous user row, which is what the mobile guest button does too).
set -uo pipefail
: "${SUPABASE_ACCESS_TOKEN:?missing}" "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" "${SUPABASE_PUBLISHABLE_KEY:?missing}"
api="https://api.supabase.com/v1/projects/${SUPABASE_PROJECT_REF}"
base="${SUPABASE_URL%/}"
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT

echo "== 1. auth config"
curl -sS --max-time 30 -H "Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}" "$api/config/auth" \
  | jq '{external_google_enabled, external_apple_enabled, external_anonymous_users_enabled, uri_allow_list, site_url}'

echo "== 2. anonymous sign-in"
code=$(curl -sS --max-time 30 -o "$tmp" -w '%{http_code}' -X POST "$base/auth/v1/signup" \
  -H "apikey: ${SUPABASE_PUBLISHABLE_KEY}" -H "Content-Type: application/json" -d '{}')
echo "status: $code"
jq '{has_access_token: (.access_token != null), user_id: .user.id, is_anonymous: .user.is_anonymous, role: .user.role, error_code, msg, error}' "$tmp" 2>/dev/null || echo "non-json response"
tok="$(jq -r '.access_token // empty' "$tmp" 2>/dev/null)"
if [ -n "$tok" ]; then
  for t in vendor_types vendors categories items; do
    rc=$(curl -sS --max-time 30 -o "$tmp" -w '%{http_code}' "$base/rest/v1/${t}?select=*&limit=1" \
      -H "apikey: ${SUPABASE_PUBLISHABLE_KEY}" -H "Authorization: Bearer $tok")
    echo "rls read ${t} with the anonymous token: status $rc, $(jq -c 'if type=="array" then {rows: length} else {code, message} end' "$tmp" 2>/dev/null || echo non-json)"
  done
  rc=$(curl -sS --max-time 30 -o "$tmp" -w '%{http_code}' "$base/rest/v1/vendor_types?select=code&limit=1" \
    -H "apikey: ${SUPABASE_PUBLISHABLE_KEY}")
  echo "same read with the publishable key only (anon role), vendor_types: status $rc, $(jq -c 'if type=="array" then {rows: length} else {code, message} end' "$tmp" 2>/dev/null || echo non-json)"
  lc=$(curl -sS --max-time 30 -o /dev/null -w '%{http_code}' -X POST "$base/auth/v1/logout" \
    -H "apikey: ${SUPABASE_PUBLISHABLE_KEY}" -H "Authorization: Bearer $tok")
  echo "logout status: $lc"
else
  echo "no session, so no rls read or logout"
fi

echo "== 3. google authorize (no redirect followed, no login attempted)"
out=$(curl -sS --max-time 30 -o "$tmp" -w '%{http_code} %{redirect_url}' -G "$base/auth/v1/authorize" \
  --data-urlencode "provider=google" --data-urlencode "redirect_to=com.jaylak.mobile://login-callback/" \
  -H "apikey: ${SUPABASE_PUBLISHABLE_KEY}")
st="${out%% *}"; loc="${out#* }"
echo "status: $st"
if [ -n "$loc" ] && [ "$loc" != "$out" ]; then
  host="${loc#*://}"; host="${host%%/*}"
  echo "redirect host: $host"
  echo "redirect has client_id: $([[ "$loc" == *client_id=* ]] && echo yes || echo no)"
  echo "redirect_uri points at this project: $([[ "$loc" == *"${SUPABASE_PROJECT_REF}"* ]] && echo yes || echo no)"
else
  echo "no redirect; body: $(head -c 300 "$tmp" | jq -c . 2>/dev/null || echo non-json)"
fi

echo "== 4. apple flag is in section 1 (external_apple_enabled)"
