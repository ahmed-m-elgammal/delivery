#!/usr/bin/env bash
# Read-only look at the Supabase test project: which migrations are applied
# and how many vendor / staff / catalog rows exist. Prints counts and names
# only, never emails or ids. Every statement runs in a READ ONLY transaction.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
# the password export inside the subshell above dies with it
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$' || true; }
echo "== migration bookkeeping tables"
q "select table_schema||'.'||table_name from information_schema.tables where table_name ilike '%migration%' order by 1"
echo "== migrations recorded by CI (count, last)"
q "select count(*)||' last='||coalesce(max(filename),'none') from public._ci_migrations"
# One line that changes if ANY row changes: added, removed, re-dated or given a
# hash. Two readings around a job are how "this run did not touch the shared
# project" is shown rather than assumed, and it is what the pull-request job
# stopped being able to do on 6 Dec when its applies were landing here.
echo "== ledger fingerprint (count, md5 over filename|applied_at|sha256)"
q "select count(*)||' md5='||coalesce(md5(string_agg(filename||'|'||applied_at::text||'|'||coalesce(sha256,''), chr(10) order by filename)),'empty') from public._ci_migrations"
echo "== public tables (count)"
q "select count(*) from information_schema.tables where table_schema='public'"
echo "== catalog and edit tables present"
q "select table_name from information_schema.tables where table_schema='public' and table_name in ('vendors','vendor_staff','categories','items','item_variants','item_edits','users','user_roles') order by 1"
echo "== item_edits policies"
q "select polname from pg_policy where polrelid = to_regclass('public.item_edits') order by 1"
echo "== catalog write policies (should be none)"
q "select polrelid::regclass||':'||polname from pg_policy where polrelid in (to_regclass('public.items'),to_regclass('public.categories'),to_regclass('public.item_variants')) and polcmd <> 'r' order by 1"
echo "== functions that touch item_edits"
q "select proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and prosrc ilike '%item_edits%' order by 1"
for t in vendors vendor_staff categories items item_variants item_edits users user_roles; do
  echo "== rows in $t"; q "select count(*) from public.$t"
done
echo "== vendors by status"; q "select status||'='||count(*) from public.vendors group by status"
echo "== user_roles by role/status"; q "select role||'/'||status||'='||count(*) from public.user_roles group by role, status"
echo "== auth users (count only)"; q "select count(*) from auth.users"
echo "== delivery fee settings"; q "select key||'='||value::text from public.settings where key in ('delivery_fee_mode','base_delivery_fee','per_km_rate','distance_factor','delivery_range_km','out_of_range_rule','extra_vendor_fee_pct') order by 1"
echo "== orders by derived status"; q "select coalesce(derived_status,'none')||'='||count(*) from public.orders group by derived_status order by 1"
echo "== order parts by delivery_mode and step"; q "select delivery_mode||'/'||status_code||'='||count(*) from public.order_parts group by delivery_mode, status_code order by 1"
echo "== parts at delivered by delivery_mode"; q "select delivery_mode||'='||count(*) from public.order_parts where status_code = 'delivered' group by delivery_mode order by 1"
echo "== orders that are terminal (every part delivered) by delivery_mode"; q "select p.delivery_mode||'='||count(*) from (select order_id, bool_and(status_code = 'delivered') as done, min(delivery_mode) as delivery_mode from public.order_parts group by order_id having bool_and(status_code = 'delivered')) p group by p.delivery_mode order by 1"
echo "== ledger entries"; q "select count(*) from public.ledger_entries"
echo "== ledger entries by type"; q "select entry_type||'='||count(*) from public.ledger_entries group by entry_type order by 1"
echo "== settlements"; q "select count(*) from public.settlements"
echo "== demo vendor"; q "select slug||'='||status from public.vendors where slug in ('demo-marketak-kitchen','pizza-corner-cycle-test','dash-cycle-kitchen') order by 1"
