#!/usr/bin/env bash
# One pharmacy in Al Arish with a catalogue, on the TEST project only.
#
# What it writes: a vendor row with the pharmacy kind, its branch with a real
# Al Arish address, seven-day opening hours, six categories and twenty-four
# shelf goods with EGP prices, two of them out of stock. supabase/seed/
# pharmacy_demo.sql carries the rows and the reasons; this file is the guard
# around it.
#
# TEST PROJECT ONLY, like tools/seed_real_menu_test.sh: it refuses unless the
# caller says out loud that this is the test project and the URL belongs to the
# project ref it was given. Nothing here can reach production.
#
# Idempotent, because every row has a deterministic id: a second run updates
# the same shop instead of opening a second one.
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" "${SUPABASE_DB_PASSWORD:?missing}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
base="${SUPABASE_URL%/}"
[ "${CYCLE_TEST_OK:-}" = "yes" ] || {
  echo "refusing to seed: set CYCLE_TEST_OK=yes, and only for the test project"
  exit 1
}
url_host="${base#*://}"
url_host="${url_host%%/*}"
case "$url_host" in
  "${SUPABASE_PROJECT_REF}.supabase.co"|"${SUPABASE_PROJECT_REF}.supabase.in") ;;
  *)
    echo "refusing to seed: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac
echo "seeding the pharmacy demo into the test project ${SUPABASE_PROJECT_REF} (${url_host})"

export PGPASSWORD="$SUPABASE_DB_PASSWORD"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"

# One transaction, and it opens with the migrations lock, the same key
# apply_migrations_supabase.sh and run_db_tests_supabase.sh take: a seed queues
# in the database and not only in the runner, so it cannot run beside an apply
# or the SQL suite. The file carries its own begin;/commit;, which the stream
# strips, so a failure halfway leaves nothing behind.
{
  echo "begin;"
  echo "set local statement_timeout = '10min';"
  echo "select pg_advisory_xact_lock(hashtext('marketak_migrations'));"
  echo "set local statement_timeout to default;"
  sed '/^begin;$/d; /^commit;$/d' "$SCRIPT_DIR/../supabase/seed/pharmacy_demo.sql"
  # what went in, so a run that half-worked is visible in its own output rather
  # than in the app
  cat <<'SQL'
select 'vendor' as what, count(*) from vendors where slug = 'el-arish-pharmacy'
union all
select 'branches', count(*) from vendor_branches b
  join vendors v on v.id = b.vendor_id where v.slug = 'el-arish-pharmacy'
union all
select 'categories', count(*) from categories c
  join vendors v on v.id = c.vendor_id where v.slug = 'el-arish-pharmacy'
union all
select 'items', count(*) from items i
  join vendors v on v.id = i.vendor_id where v.slug = 'el-arish-pharmacy'
union all
select 'items out of stock', count(*) from items i
  join vendors v on v.id = i.vendor_id
  where v.slug = 'el-arish-pharmacy' and not i.is_available
union all
select 'variants', count(*) from item_variants x
  join items i on i.id = x.item_id
  join vendors v on v.id = i.vendor_id where v.slug = 'el-arish-pharmacy';
SQL
  echo "commit;"
} | psql "$CONN" -v ON_ERROR_STOP=1 --no-psqlrc
