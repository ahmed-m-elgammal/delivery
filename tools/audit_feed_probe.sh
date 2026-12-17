#!/usr/bin/env bash
# Read-only look at audit_feed: the ledger's newest file, whether 0219 is
# recorded, which columns the view exposes, and whether the client roles may
# select it. Changes nothing; every statement runs in a read-only transaction.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"; export PGPASSWORD="$SUPABASE_DB_PASSWORD"
LABEL="${1:-unknown}"
psql "$CONN" -X -q -v ON_ERROR_STOP=1 -v VERBOSITY=sqlstate <<SQL | tee /tmp/out.txt
begin read only;
select 'label: $LABEL';
select 'ledger newest: ' || coalesce(max(filename),'none') || ', count ' || count(*) from public._ci_migrations;
select '0219 recorded: ' || (exists (select 1 from public._ci_migrations where filename like '0219%'))::text;
select 'audit_feed exists: ' || (to_regclass('public.audit_feed') is not null)::text;
select 'columns: ' || coalesce(string_agg(column_name, ',' order by ordinal_position),'none')
  from information_schema.columns where table_schema='public' and table_name='audit_feed';
select 'authenticated can select: ' || coalesce(has_table_privilege('authenticated','public.audit_feed','SELECT')::text,'n/a')
     || ', anon can select: ' || coalesce(has_table_privilege('anon','public.audit_feed','SELECT')::text,'n/a');
select 'view owner: ' || coalesce((select pg_get_userbyid(relowner) from pg_class where oid='public.audit_feed'::regclass),'none');
select 'audit_log RLS: ' || coalesce((select relrowsecurity::text from pg_class where oid='public.audit_log'::regclass),'no table');
select 'authenticated can execute order_code(uuid): ' || coalesce(has_function_privilege('authenticated','public.order_code(uuid)','EXECUTE')::text,'n/a')
     || ', anon: ' || coalesce(has_function_privilege('anon','public.order_code(uuid)','EXECUTE')::text,'n/a');
select 'view is security_invoker: ' || coalesce((select (reloptions::text like '%security_invoker=true%')::text from pg_class where oid='public.audit_feed'::regclass),'n/a');
select 'audit_log policies: ' || coalesce((select string_agg(policyname || '(' || cmd || ')', ' ; ') from pg_policies where schemaname='public' and tablename='audit_log'),'none');
commit;
SQL
{ echo "### audit feed probe: $LABEL"; echo '```'; cat /tmp/out.txt; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
