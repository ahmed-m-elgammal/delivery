#!/usr/bin/env bash
# Apply pending migrations to the marketak-test Supabase project, in order.
# Ali 3 Dec 2026 (Telegram 52064110): the test project only, never the real
# one. Credentials come from the environment and are never printed.
# Tracks applied files in public._ci_migrations so reruns apply only new
# migrations; the tracking row is written in the same transaction as its
# migration, so a crash mid-way re-applies cleanly. Migrations are
# immutable once on main, so a recorded file is never re-applied or edited.
: "${SUPABASE_DB_PASSWORD:?SUPABASE_DB_PASSWORD env var required}"
# the conn resolver is sourced inside command substitution, so its export
# of PGPASSWORD dies with that subshell; the psql calls below run here
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
  "create table if not exists public._ci_migrations (
     filename text primary key,
     applied_at timestamptz not null default now());"

# every public table carries RLS (test 007); with no policies this denies
# all non-owners, and CI connects as the owner, so tracking is unaffected
psql "$CONN" -v ON_ERROR_STOP=1 -q -c \
  "alter table public._ci_migrations enable row level security;"

for f in supabase/migrations/*.sql; do
  name="$(basename "$f")"
  applied="$(psql "$CONN" -tA -c \
    "select 1 from public._ci_migrations where filename = '$name'")"
  if [ "$applied" = "1" ]; then
    continue
  fi
  echo "== apply $name"
  { cat "$f"
    printf "insert into public._ci_migrations (filename) values ('%s');\n" "$name"
  } | psql "$CONN" -v ON_ERROR_STOP=1 -q --single-transaction
done
echo "MIGRATIONS APPLIED TO MARKETAK-TEST"
