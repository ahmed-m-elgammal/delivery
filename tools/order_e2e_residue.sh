#!/usr/bin/env bash
# Prints what an earlier order e2e run left behind for its customer, and fails
# when anything is still there.
#
# A count that only prints is a check that cannot fail, so the readings are a
# gate: with --expect clean (the default) the script exits 1 when the customer
# still has orders or ledger rows. --expect any is for the reading taken before
# the seed, where residue is exactly what a previous failed run left and the
# seed is about to clear it.
#
# Read-only: it selects, it never writes.
#
# It covers the rider money leg as well as the customer's rows: that leg settles
# the e2e rider, and a settlement and its ledger entry are account-level, so
# they carry no order_id and no order-shaped count would ever see them. The
# three rider counts are read here for the same reason the order counts are: a
# count that only prints cannot fail.
set -euo pipefail
expect=clean
while [ $# -gt 0 ]; do
  case "$1" in
    --expect) expect="${2:?--expect needs clean or any}"; shift 2 ;;
    --expect=*) expect="${1#*=}"; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
case "$expect" in clean|any) ;; *) echo "--expect must be clean or any, not $expect" >&2; exit 2 ;; esac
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
echo "residue for the order e2e customer (e2e-customer@marketak.test), expect=$expect:"
psql "$CONN" -v ON_ERROR_STOP=1 -q -tA -F ' | ' -v ce="e2e-customer@marketak.test" \
  -v re="e2e-rider@marketak.test" <<'SQL'
select 'orders for the e2e customer', count(*)
  from public.orders o join public.users u on u.id = o.customer_id
 where u.email = :'ce';
select 'ledger entries for those orders', count(*)
  from public.ledger_entries le
  join public.orders o on o.id = le.order_id
  join public.users u on u.id = o.customer_id
 where u.email = :'ce';
select 'orders pointing at address ' || a.id, count(o.id)
  from public.addresses a
  left join public.orders o on o.address_id = a.id
  join public.users u on u.id = a.user_id
 where u.email = :'ce'
 group by a.id
 order by a.id;
select 'address rows for the e2e customer (fixture, not residue)', count(*)
  from public.addresses a join public.users u on u.id = a.user_id
 where u.email = :'ce' and a.deleted_at is null;
select 'settlements for the e2e rider', count(*)
  from public.settlements s join public.users u on u.id = s.account_id
 where u.email = :'re';
select 'ledger entries on the e2e rider account', count(*)
  from public.ledger_entries le join public.users u on u.id = le.account_id
 where u.email = :'re' and le.account_type = 'rider';
select 'riders row for the e2e rider', count(*)
  from public.riders r join public.users u on u.id = r.user_id
 where u.email = :'re';
SQL
left="$(psql "$CONN" -v ON_ERROR_STOP=1 -q -tA -v ce="e2e-customer@marketak.test" \
  -v re="e2e-rider@marketak.test" <<'SQL'
select (select count(*) from public.orders o join public.users u on u.id = o.customer_id
         where u.email = :'ce')
     + (select count(*) from public.ledger_entries le
          join public.orders o on o.id = le.order_id
          join public.users u on u.id = o.customer_id
         where u.email = :'ce')
     + (select count(*) from public.settlements s join public.users u on u.id = s.account_id
         where u.email = :'re')
     + (select count(*) from public.ledger_entries le join public.users u on u.id = le.account_id
         where u.email = :'re' and le.account_type = 'rider')
     + (select count(*) from public.riders r join public.users u on u.id = r.user_id
         where u.email = :'re');
SQL
)"
left="$(printf '%s' "$left" | tr -d '[:space:]')"
echo "residue rows left: $left"
if [ "$expect" = clean ] && [ "${left:-0}" != "0" ]; then
  echo "::error::the order e2e left $left rows behind for its customer; the next run would start on top of them"
  exit 1
fi
