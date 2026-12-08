#!/usr/bin/env bash
# Resolve a working psql connection string for the marketak-test project.
# The direct db host is IPv6-only on newer Supabase projects and GitHub
# runners are IPv4, so fall back to the pooler (aws-0 and aws-1 prefixes,
# common regions). The shared pooler serves session mode on 5432 and
# transaction mode on 6543 (Supabase docs, checked 5 Dec 2026); only 5432 is
# offered here, because apply_migrations_supabase.sh serialises on a session
# advisory lock and transaction pooling drops session state between commits,
# so a 6543 connection would make that lock a lie rather than a failure.
# Set SUPABASE_DB_HOST to host:port to skip probing and try exactly that
# host with user postgres.<ref>; probing stays the fallback.
# Credentials stay in PGPASSWORD and are never printed; failure
# diagnostics contain host names and psql error text only.
# Usage: CONN="$(source tools/supabase_conn.sh)"

# A caller that already has a connection string - a scratch database, a local
# cluster, the seed queue test - passes it in SUPABASE_DB_URL and nothing is
# probed. It is handed to psql as it is, so the caller carries the password in
# it (or in PGPASSWORD) rather than here.
if [ -n "${SUPABASE_DB_URL:-}" ]; then
  printf '%s' "$SUPABASE_DB_URL"
  return 0 2>/dev/null || exit 0
fi

: "${SUPABASE_PROJECT_REF:?SUPABASE_PROJECT_REF env var required}"
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

# No command substitution around try_conn: a subshell would discard the
# _errs appends that the failure diagnostics need (review B5).
_regions="eu-central-1 eu-west-1 eu-west-2 eu-west-3 eu-north-1 me-central-1 me-south-1 us-east-1 us-east-2 us-west-1 us-west-2 ap-southeast-1 ap-southeast-2 ap-south-1 ap-northeast-1 ap-northeast-2 sa-east-1 ca-central-1"
_resolved=""
_errs=""

try_conn() {
  local conn="$1" label="$2" out
  if out="$(psql "$conn" -tA -c 'select 1' 2>&1)"; then
    _resolved="$conn"
    return 0
  fi
  _errs="${_errs}-- ${label}: $(printf '%s' "$out" | head -1)"$'\n'
  return 1
}

if [ -n "${SUPABASE_DB_HOST:-}" ]; then
  try_conn "host=${SUPABASE_DB_HOST%%:*} port=${SUPABASE_DB_HOST##*:} dbname=postgres user=postgres.${SUPABASE_PROJECT_REF} sslmode=require connect_timeout=10" "SUPABASE_DB_HOST"
else
  try_conn "host=db.${SUPABASE_PROJECT_REF}.supabase.co port=5432 dbname=postgres user=postgres sslmode=require connect_timeout=10" "direct" || {
    for _prefix in aws-0 aws-1; do
      for _region in $_regions; do
        for _port in 5432; do
          try_conn "host=${_prefix}-${_region}.pooler.supabase.com port=${_port} dbname=postgres user=postgres.${SUPABASE_PROJECT_REF} sslmode=require connect_timeout=10" "${_prefix}-${_region}:${_port}" && break 3
        done
      done
    done
  }
fi

if [ -n "$_resolved" ]; then
  printf '%s' "$_resolved"
  return 0 2>/dev/null || exit 0
fi

{
  echo "could not connect to marketak-test; per-candidate errors follow"
  echo "DNS for direct host:"
  getent hosts "db.${SUPABASE_PROJECT_REF}.supabase.co" || echo "  no address records"
  printf '%s' "$_errs"
} >&2
return 1 2>/dev/null || exit 1
