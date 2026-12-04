#!/usr/bin/env bash
# Prints https://<worker>.<account subdomain>.workers.dev for a worker name, or
# nothing when Cloudflare credentials are not available (fork pull requests get
# no secrets). The address follows from the name and the account's workers.dev
# subdomain, so nobody has to copy it by hand.
# Usage: CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=... tools/cf_worker_url.sh marketak-menu-photos
set -uo pipefail
worker="${1:?worker name}"
if [ -z "${CLOUDFLARE_API_TOKEN:-}" ] || [ -z "${CLOUDFLARE_ACCOUNT_ID:-}" ]; then exit 0; fi
sub=$(curl -sS --max-time 20 \
  "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/workers/subdomain" \
  -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
  | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin)["result"]["subdomain"])
except Exception:
    pass' 2>/dev/null || true)
if [ -n "$sub" ]; then echo "https://${worker}.${sub}.workers.dev"; fi
