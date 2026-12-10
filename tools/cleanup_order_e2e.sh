#!/usr/bin/env bash
# Removes the order e2e test's own rows from the test project
# (tools/seed_order_e2e.sh creates the fixtures, web/scripts/order-e2e.mjs uses
# them). Runs after the test whether it passed or failed.
#
# It deletes only the e2e customer's orders (with their lines, events,
# notifications, promo uses and ledger rows) and the E2E10 promo, and it puts
# back the delivery fee settings the seed pinned (it reads them from the
# E2E_PREV_* values the seed left in $GITHUB_ENV). The logins, the demo vendor
# and its menu stay, so the next run is fast.
#
# order_events (0005), order_item_price_events (0006) and ledger_entries (0008)
# are append-only: each trigger is
# disabled inside the same transaction that removes the test's rows and turned
# back on before the commit.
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
    echo "refusing to clean: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac

CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
psql "$CONN" -v ON_ERROR_STOP=1 -q -v ce="e2e-customer@marketak.test" \
  -v re="e2e-rider@marketak.test" \
  -v pm="${E2E_PREV_FEE_MODE:-}" -v bf="${E2E_PREV_BASE_FEE:-}" <<'SQL'
begin;
create temp table e2e_order on commit drop as
  select o.id from public.orders o join public.users u on u.id = o.customer_id
   where u.email = :'ce';
create temp table e2e_part on commit drop as
  select p.id from public.order_parts p where p.order_id in (select id from e2e_order);
create temp table e2e_ledger on commit drop as
  select le.id from public.ledger_entries le where le.order_id in (select id from e2e_order);
alter table public.ledger_entries disable trigger ledger_entries_append_only;
delete from public.ledger_entries where id in (select id from e2e_ledger);
alter table public.ledger_entries enable trigger ledger_entries_append_only;
delete from public.notifications where order_id in (select id from e2e_order);
-- the promo use rows point at the order and the promo, and neither cascades
delete from public.promo_uses where order_id in (select id from e2e_order);
-- a refusal points at the part; the e2e never refuses, so this is usually 0
delete from public.refusals where part_id in (select id from e2e_part);
alter table public.order_events disable trigger order_events_append_only;
delete from public.order_events where order_id in (select id from e2e_order);
alter table public.order_events enable trigger order_events_append_only;
-- weight items record price events, append-only like the timeline
alter table public.order_item_price_events disable trigger order_item_price_events_append_only;
delete from public.order_item_price_events where order_item_id in
  (select id from public.order_items where part_id in (select id from e2e_part));
alter table public.order_item_price_events enable trigger order_item_price_events_append_only;
delete from public.order_items where part_id in (select id from e2e_part);
delete from public.order_parts where id in (select id from e2e_part);
delete from public.orders where id in (select id from e2e_order);
-- the money leg settles the e2e rider, and a settlement is account-level: it
-- carries no order_id, so it is removed by account, together with its own
-- ledger entry, before the rider row goes
create temp table e2e_rider on commit drop as
  select u.id from public.users u where u.email = :'re';
alter table public.ledger_entries disable trigger ledger_entries_append_only;
delete from public.ledger_entries
 where settlement_id in (select id from public.settlements where account_id in (select id from e2e_rider));
alter table public.ledger_entries enable trigger ledger_entries_append_only;
delete from public.settlements where account_id in (select id from e2e_rider);
delete from public.riders where user_id in (select id from e2e_rider);
delete from public.promos where upper(code) = 'E2E10';
-- put back the fee settings the seed pinned (empty means it never got that far).
-- nullif first: an empty psql variable is a constant, so Postgres folds
-- ''::jsonb at plan time and errors before the guard can exclude the row, which
-- is what killed the cleanup after the seed failed in run 47528765429.
update public.settings set value = nullif(:'pm','')::jsonb
 where key = 'delivery_fee_mode' and :'pm' <> '';
update public.settings set value = nullif(:'bf','')::jsonb
 where key = 'base_delivery_fee' and :'bf' <> '';
-- put the demo vendor's test mark back: the seed clears it so the walk can
-- browse the vendor as a customer would, and 0159 hides a test vendor from
-- customers again once the run is over
update public.vendors set is_test = true where slug = 'demo-marketak-kitchen';
commit;
SQL
echo "order e2e cleanup done: the e2e customer's orders and the E2E10 promo are gone"
