#!/usr/bin/env bash
# Removes the dashboards cycle's own rows from the test project
# (tools/seed_dash_cycle.sh creates them, web/scripts/dashboards-cycle.mts uses
# them). Runs after the cycle whether it passed or failed, so a failed run does
# not leave an order on the admin and vendor boards of the next run.
#
# It deletes only this cycle's data: the cycle customer's orders and the
# notifications they raised, the cycle vendor's menu and pending edits, the cash
# ledger and settlements the delivery and the settle step wrote (0060, 0059),
# and any vendor the cycle's admin-create step made (slug dash-cycle-new-*).
# The logins, the vendor row and its branch stay, so the next run reuses them.
#
# order_events is append-only (0005) and so is ledger_entries (0008): their
# deletes are refused by a trigger. The cycle's rows are test data, so this
# script disables each of those triggers inside the same transaction that
# removes the rows and turns it back on before committing. Nothing else in the
# schema is touched.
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
psql "$CONN" -v ON_ERROR_STOP=1 -q -v ce="cycle-dash-customer@marketak.test" <<'SQL'
begin;
create temp table cycle_order on commit drop as
  select o.id from public.orders o join public.users u on u.id = o.customer_id
   where u.email = :'ce';
create temp table cycle_part on commit drop as
  select p.id from public.order_parts p where p.order_id in (select id from cycle_order);
create temp table cycle_account on commit drop as
  select 'vendor'::text as account_type, v.id as account_id from public.vendors v
   where v.slug = 'dash-cycle-kitchen' or v.slug like 'dash-cycle-new-%'
  union all
  select 'rider', u.id from public.users u where u.email = :'ce';

-- the money rows first: they reference the orders, the parts and the accounts
-- removed below, and the ledger refuses a delete without its trigger off
create temp table cycle_ledger on commit drop as
  select le.id from public.ledger_entries le
   where le.order_id in (select id from cycle_order)
      or (le.account_type, le.account_id) in (select account_type, account_id from cycle_account);
alter table public.ledger_entries disable trigger ledger_entries_append_only;
delete from public.ledger_entries where id in (select id from cycle_ledger);
alter table public.ledger_entries enable trigger ledger_entries_append_only;
delete from public.settlements
 where (account_type, account_id) in (select account_type, account_id from cycle_account);

-- the status changes this cycle made wrote the customer's notification rows
-- (0047), and they point at the order and the part
delete from public.notifications where order_id in (select id from cycle_order);

alter table public.order_events disable trigger order_events_append_only;
delete from public.order_events where order_id in (select id from cycle_order);
alter table public.order_events enable trigger order_events_append_only;

-- the promo legs' redemptions point at the orders and the codes below
delete from public.promo_uses
 where order_id in (select id from cycle_order)
    or promo_id in (select id from public.promos where code like 'CY-%');
delete from public.order_items where part_id in (select id from cycle_part);
delete from public.order_parts where id in (select id from cycle_part);
delete from public.orders where id in (select id from cycle_order);
delete from public.promos where code like 'CY-%';

delete from public.item_edits where vendor_id in
  (select id from public.vendors where slug = 'dash-cycle-kitchen' or slug like 'dash-cycle-new-%');
delete from public.items where vendor_id in
  (select id from public.vendors where slug = 'dash-cycle-kitchen' or slug like 'dash-cycle-new-%');
delete from public.categories where vendor_id in
  (select id from public.vendors where slug = 'dash-cycle-kitchen' or slug like 'dash-cycle-new-%');

-- a vendor the cycle created through the admin dashboard is removed whole
delete from public.vendor_staff where vendor_id in
  (select id from public.vendors where slug like 'dash-cycle-new-%');
delete from public.vendor_branches where vendor_id in
  (select id from public.vendors where slug like 'dash-cycle-new-%');
delete from public.vendors where slug like 'dash-cycle-new-%';
commit;
SQL
echo "dashboards cycle cleanup done: this cycle's orders, money rows, menu and created vendors are gone"
