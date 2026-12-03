#!/usr/bin/env bash
# Resolve a working psql connection string for the marketak-test project.
# The direct db host is IPv6-only on newer Supabase projects and GitHub
# runners are IPv4, so fall back to the pooler across the common regions.
# Port 5432 on the pooler host is transaction mode; that is fine here
# because every multi-statement interaction is a single transaction.
# Credentials stay in PGPASSWORD and are never printed.
# Usage: CONN="$(source tools/supabase_conn.sh)"

: "${SUPABASE_PROJECT_REF:?SUPABASE_PROJECT_REF env var required}"
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

_direct="host=db.${SUPABASE_PROJECT_REF}.supabase.co port=5432 dbname=postgres user=postgres sslmode=require connect_timeout=10"
if psql "$_direct" -tA -c 'select 1' >/dev/null 2>&1; then
  printf '%s' "$_direct"
  return 0 2>/dev/null || exit 0
fi

for _region in eu-central-1 eu-west-1 eu-west-2 me-central-1 us-east-1 us-east-2 us-west-1 ap-southeast-1 ap-south-1; do
  _pool="host=aws-0-${_region}.pooler.supabase.com port=5432 dbname=postgres user=postgres.${SUPABASE_PROJECT_REF} sslmode=require connect_timeout=10"
  if psql "$_pool" -tA -c 'select 1' >/dev/null 2>&1; then
    printf '%s' "$_pool"
    return 0 2>/dev/null || exit 0
  fi
done

echo "could not connect to marketak-test (direct host or session pooler)" >&2
return 1 2>/dev/null || exit 1
