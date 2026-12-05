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
# Rider-ceiling trace: read-only, prints ids so the actor can be identified.
echo "== A: platform parts waiting at ready"
q "select p.id::text||' rider='||coalesce(p.rider_id::text,'null')||' role='||coalesce((select ur.role from public.user_roles ur where ur.user_id = p.rider_id and ur.status = 'approved' limit 1),'none')||' ready_at='||coalesce(p.ready_at::text,'null')||' advance_events='||(select count(*) from public.order_events e where e.part_id = p.id and e.status_code in ('picked_up','on_the_way'))::text from public.order_parts p where p.delivery_mode = 'platform_riders' and p.status_code = 'ready' order by p.ready_at nulls last"
echo "== B: the delivered platform part and its actor"
q "select p.id::text||' rider='||coalesce(p.rider_id::text,'null')||' actor_role='||coalesce(e.actor_role,'none')||' actor_id='||coalesce(e.actor_id::text,'null')||' at='||coalesce(e.at::text,'null') from public.order_parts p join public.status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code left join public.order_events e on e.part_id = p.id and e.status_code = 'delivered' where p.delivery_mode = 'platform_riders' and ss.is_terminal and ss.kind = 'normal'"
echo "== demo vendor"; q "select slug||'='||status from public.vendors where slug in ('demo-marketak-kitchen','pizza-corner-cycle-test','dash-cycle-kitchen') order by 1"
