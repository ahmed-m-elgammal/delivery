#!/usr/bin/env bash
# Apply migrations and run the SQL test suite against a scratch Postgres.
# Usage: tools/run_db_tests.sh "postgresql://user@host/db" [--no-postgis]
# --no-postgis rewrites geography(Point,4326) to point for local runs where
# the PostGIS extension is not installed. CI runs the real migrations against
# a postgis image, so the transform is for local development only.
set -euo pipefail
DB_URL="${1:?database URL required}"
MODE="${2:-}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Minimal auth schema stub so migrations load on plain Postgres.
# On Supabase the auth schema already exists and this is a no-op.
psql "$DB_URL" -v ON_ERROR_STOP=1 -q <<'SQL'
create schema if not exists auth;
create table if not exists auth.users (id uuid primary key);
do $stub$ begin
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'auth' and p.proname = 'uid') then
    create function auth.uid() returns uuid language sql stable as 'select null::uuid';
  end if;
end $stub$;
-- Local stand-in for Supabase's authenticated role. Created before the
-- migrations with Supabase's default privileges, so migration 0027's
-- revoke/column-grant shapes it exactly as on the managed project.
do $stub$ begin
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
end $stub$;
grant usage on schema public, auth to authenticated;
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant usage on sequences to authenticated;
SQL

for f in "$ROOT"/supabase/migrations/*.sql; do
  name="$(basename "$f")"
  if [ "$MODE" = "--no-postgis" ]; then
    sed -e 's/create extension if not exists postgis;/select 1; -- postgis skipped locally/' \
        -e 's/create extension if not exists pgcrypto;/select 1; -- pgcrypto skipped locally/' \
        -e 's/geography(Point, 4326)/point/g' \
        -e "s/ST_GeogFromText('SRID=4326;POINT(\\([0-9.]*\\) \\([0-9.]*\\))')/point(\\2, \\1)/g" \
        "$f" > "$WORK/$name"
  else
    cp "$f" "$WORK/$name"
  fi
  echo "== apply $name"
  psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$WORK/$name"
done


for t in "$ROOT"/supabase/tests/*.sql; do
  name="$(basename "$t")"
  if [ "$MODE" = "--no-postgis" ]; then
    sed -e "s/ST_GeogFromText('SRID=4326;POINT(\\([0-9.]*\\) \\([0-9.]*\\))')/point(\\2, \\1)/g" \
        "$t" > "$WORK/test-$name"
  else
    cp "$t" "$WORK/test-$name"
  fi
  echo "== test $name"
  psql "$DB_URL" -v ON_ERROR_STOP=1 -q -f "$WORK/test-$name"
done
echo "ALL DB TESTS PASSED"
