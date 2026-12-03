#!/usr/bin/env bash
# Apply pending migrations to the marketak-test Supabase project, in order.
# Ali 3 Dec 2026 (Telegram 52064110): the test project only, never the real
# one. Credentials come from the environment and are never printed.
# Tracks applied files in public._ci_migrations so reruns apply only new
# migrations. Migrations are immutable once on main, so a recorded file is
# never re-applied or edited.
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?SUPABASE_PROJECT_REF env var required}"
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"

export PGPASSWORD="$SUPABASE_DB_PASSWORD"
CONN="host=db.${SUPABASE_PROJECT_REF}.supabase.co port=5432 dbname=postgres user=postgres sslmode=require"

psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
  "create table if not exists public._ci_migrations (
     filename text primary key,
     applied_at timestamptz not null default now());"

for f in supabase/migrations/*.sql; do
  name="$(basename "$f")"
  applied="$(psql "$CONN" -tA -c \
    "select 1 from public._ci_migrations where filename = '$name'")"
  if [ "$applied" = "1" ]; then
    continue
  fi
  echo "== apply $name"
  psql "$CONN" -v ON_ERROR_STOP=1 -q --single-transaction -f "$f"
  psql "$CONN" -q -c \
    "insert into public._ci_migrations (filename) values ('$name');"
done
echo "MIGRATIONS APPLIED TO MARKETAK-TEST"
