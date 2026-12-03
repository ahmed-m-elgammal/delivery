#!/usr/bin/env bash
# Read-only check of the Supabase project through the Management API.
# Prints only non-secret facts (project name, status, auth switches).
set -euo pipefail
: "${SUPABASE_ACCESS_TOKEN:?missing}" "${SUPABASE_PROJECT_REF:?missing}"
api="https://api.supabase.com/v1/projects/${SUPABASE_PROJECT_REF}"
hdr="Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}"
echo "== project"
curl -fsS -H "$hdr" "$api" | jq '{name, status, region, ref_matches: (.id == env.SUPABASE_PROJECT_REF)}'
echo "== auth config (switches only)"
curl -fsS -H "$hdr" "$api/config/auth" | jq '{
  site_url, uri_allow_list,
  disable_signup, mailer_autoconfirm, external_email_enabled,
  external_anonymous_users_enabled,
  external_apple_enabled, external_google_enabled,
  password_min_length, mailer_otp_exp, smtp_configured: (.smtp_host != null and .smtp_host != "")
}'
echo "== url and key shape"
[ -n "${SUPABASE_URL:-}" ] && echo "url host ends with supabase.co: $([[ "$SUPABASE_URL" == *.supabase.co ]] && echo yes || echo no); contains ref: $([[ "$SUPABASE_URL" == *"$SUPABASE_PROJECT_REF"* ]] && echo yes || echo no)"
[ -n "${SUPABASE_PUBLISHABLE_KEY:-}" ] && echo "publishable key prefix ok: $([[ "$SUPABASE_PUBLISHABLE_KEY" == sb_publishable_* ]] && echo yes || echo no)"
