#!/usr/bin/env bash
# Read-only check of the Supabase project through the Management API.
# Prints only non-secret facts (project name, status, auth switches).
# Fails loudly when a field it relies on is missing, so a renamed API field
# never reads as a real "false".
set -euo pipefail
: "${SUPABASE_ACCESS_TOKEN:?missing}" "${SUPABASE_PROJECT_REF:?missing}"
api="https://api.supabase.com/v1/projects/${SUPABASE_PROJECT_REF}"
hdr="Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}"
get() { curl -fsS --max-time 30 -H "$hdr" "$1"; }

echo "== project"
get "$api" | jq -e '{name, status, region, ref_matches: (.id == env.SUPABASE_PROJECT_REF)}
  | select(.name != null and .status != null)' \
  || { echo "could not read the project"; exit 1; }

echo "== auth config (switches only)"
get "$api/config/auth" | jq -e '
  def need(k): if has(k) then .[k] else error("auth config is missing " + k) end;
  {
    site_url: need("site_url"), uri_allow_list: need("uri_allow_list"),
    disable_signup: need("disable_signup"), mailer_autoconfirm: need("mailer_autoconfirm"),
    external_email_enabled: need("external_email_enabled"),
    external_phone_enabled: need("external_phone_enabled"),
    external_anonymous_users_enabled: need("external_anonymous_users_enabled"),
    external_apple_enabled: need("external_apple_enabled"),
    external_google_enabled: need("external_google_enabled"),
    password_min_length: need("password_min_length"),
    smtp_configured: ((.smtp_host // "") != "")
  }' || { echo "could not read the auth config"; exit 1; }

echo "== url and key shape"
if [ -n "${SUPABASE_URL:-}" ]; then
  echo "url host ends with supabase.co: $([[ "$SUPABASE_URL" == *.supabase.co ]] && echo yes || echo no); contains ref: $([[ "$SUPABASE_URL" == *"$SUPABASE_PROJECT_REF"* ]] && echo yes || echo no)"
else
  echo "SUPABASE_URL missing"
fi
if [ -n "${SUPABASE_PUBLISHABLE_KEY:-}" ]; then
  echo "publishable key prefix ok: $([[ "$SUPABASE_PUBLISHABLE_KEY" == sb_publishable_* ]] && echo yes || echo no)"
else
  echo "SUPABASE_PUBLISHABLE_KEY missing"
fi
