#!/usr/bin/env bash
# Read-only dump of live object facts in marketak-test for comparison with
# migration files elsewhere. READ ONLY transactions, lock_timeout 2s. Prints
# names, hashes, types only.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; set local lock_timeout='2s'; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$\|^SET$' || true; }
echo "== FN"
q "select 'FN|'||proname||'|'||pg_get_function_identity_arguments(oid)||'|'||pg_get_function_result(oid)||'|'||md5(prosrc)||'|'||length(prosrc)||'|'||prosecdef||'|'||coalesce(array_to_string(proconfig,','),'') from pg_proc where pronamespace='public'::regnamespace order by 1"
q "select 'FNACL|'||proname||'|'||pg_get_function_identity_arguments(oid)||'|'||coalesce(array_to_string(proacl,','),'null') from pg_proc where pronamespace='public'::regnamespace order by 1"
q "select 'COL|'||table_name||'|'||column_name||'|'||data_type||'|'||is_nullable||'|'||coalesce(column_default,'') from information_schema.columns where table_schema='public' order by 1"
q "select 'IDX|'||indexname||'|'||indexdef from pg_indexes where schemaname='public' order by 1"
q "select 'TRG|'||tgname||'|'||tgrelid::regclass||'|'||pg_get_triggerdef(oid) from pg_trigger where not tgisinternal and tgrelid in (select oid from pg_class where relnamespace='public'::regnamespace) order by 1"
q "select 'POL|'||tablename||'|'||policyname||'|'||cmd||'|'||coalesce(qual,'')||'|'||coalesce(with_check,'') from pg_policies where schemaname='public' order by 1"
q "select 'CON|'||conrelid::regclass||'|'||conname||'|'||pg_get_constraintdef(oid) from pg_constraint where connamespace='public'::regnamespace order by 1"
q "select 'PUB|'||tablename from pg_publication_tables where pubname='supabase_realtime' and schemaname='public'"
q "select 'SET|'||key||'|'||left(value::text,60) from settings order by 1" 
