#!/usr/bin/env bash
# Read-only audit of public._ci_migrations against the migration files in this
# checkout, plus what migrations 0049 to 0053 left in the marketak-test
# project. Prints file names, hashes, counts and object names only. Every
# statement runs in a READ ONLY transaction.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$' || true; }

echo "== ledger columns"
q "select column_name from information_schema.columns where table_schema='public' and table_name='_ci_migrations' order by ordinal_position"
echo "== ledger rows from 0044 on"
q "select filename||' '||to_char(applied_at,'MM-DD HH24:MI') from public._ci_migrations where filename >= '0044' order by filename"
echo "== ledger rows with no file on this checkout"
q "select filename from public._ci_migrations order by filename" | while read -r f; do
  [ -f "supabase/migrations/$f" ] || echo "$f"
done
echo "== files on this checkout newer than 0043 and whether recorded"
for f in supabase/migrations/004[4-9]*.sql supabase/migrations/005*.sql; do
  [ -f "$f" ] || continue
  n="$(basename "$f")"
  r="$(q "select count(*) from public._ci_migrations where filename='$n'")"
  echo "$n recorded=$r sha=$(sha256sum "$f" | cut -c1-12)"
done
echo "== order_code and the functions whose body should use it"
q "select 'order_code exists='||count(*) from pg_proc where proname='order_code' and pronamespace='public'::regnamespace"
q "select proname||' uses_order_code='||(prosrc like '%order_code(%') from pg_proc where pronamespace='public'::regnamespace and proname in ('vendor_card_json','admin_order_json') order by 1"
echo "== functions from 0049..0053 (name, body md5, body length)"
q "select proname||' md5='||left(md5(prosrc),10)||' len='||length(prosrc) from pg_proc where pronamespace='public'::regnamespace and proname in ('list_settings_history','setting_value_ok','update_settings','vendor_board','vendor_board_card','vendor_card_json','vendor_order_action','order_code','update_vendor_branch','vendor_branches_sync_i18n','menu_search_key','vendor_menu_page','set_item_availability','apply_live_item_edit','approve_item_edit','admin_orders_guard','admin_order_json','admin_order_row','admin_orders_page','admin_open_orders','admin_list_riders','admin_assign_rider','admin_cancel_order') order by proname"
echo "== other objects"
q "select 'index item_edits_one_pending_per_item='||count(*) from pg_indexes where indexname='item_edits_one_pending_per_item'"
q "select 'vendor_branches i18n columns='||count(*) from information_schema.columns where table_name='vendor_branches' and column_name in ('name_i18n','address_i18n')"
q "select 'trigger vendor_branches_sync_i18n='||count(*) from pg_trigger where tgname='vendor_branches_sync_i18n'"
q "select 'setting_rules rows='||count(*) from public.setting_rules"
q "select 'published tables='||string_agg(tablename,',' order by tablename) from pg_publication_tables where pubname='supabase_realtime' and schemaname='public'"
q "select 'grants vendor_board anon='||has_function_privilege('anon','vendor_board(uuid)','execute')||' auth='||has_function_privilege('authenticated','vendor_board(uuid)','execute')"
q "select 'grants admin_order_json auth='||has_function_privilege('authenticated','admin_order_json(uuid)','execute')"
