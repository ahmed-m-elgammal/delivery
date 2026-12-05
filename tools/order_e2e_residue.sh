#!/usr/bin/env bash
# Prints what an earlier order e2e run left behind for its customer, so a run can
# show the residue going to zero instead of asking anyone to trust two green runs
# in a row. Read-only: it selects, it never writes.
#
# Called twice by .github/workflows/order-e2e.yml: before the seed, which is what
# a previous run left, and after the cleanup, which is what is left now. The seed
# clears the customer's orders itself (tools/cleanup_order_e2e.sh), so the second
# reading is the one that proves the residue is actually gone: run 47528765429
# failed on a stale order still pointing at the address the seed replaces.
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" \
  "${SUPABASE_DB_PASSWORD:?missing}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
base="${SUPABASE_URL%/}"
url_host="${base#*://}"
url_host="${url_host%%/*}"
case "$url_host" in
  "${SUPABASE_PROJECT_REF}.supabase.co"|"${SUPABASE_PROJECT_REF}.supabase.in") ;;
  *)
    echo "refusing to read: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
echo "residue for the order e2e customer (e2e-customer@marketak.test):"
psql "$CONN" -v ON_ERROR_STOP=1 -q -tA -F ' | ' -v ce="e2e-customer@marketak.test" <<'SQL'
select 'orders for the e2e customer', count(*)
  from public.orders o join public.users u on u.id = o.customer_id
 where u.email = :'ce';
select 'address rows for the e2e customer', count(*)
  from public.addresses a join public.users u on u.id = a.user_id
 where u.email = :'ce';
select 'orders pointing at address ' || a.id, count(o.id)
  from public.addresses a
  left join public.orders o on o.address_id = a.id
  join public.users u on u.id = a.user_id
 where u.email = :'ce'
 group by a.id
 order by a.id;
select 'ledger entries for those orders', count(*)
  from public.ledger_entries le
  join public.orders o on o.id = le.order_id
  join public.users u on u.id = o.customer_id
 where u.email = :'ce';
SQL
