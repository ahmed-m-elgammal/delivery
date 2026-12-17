#!/usr/bin/env bash
# Read-only: the self-signup switch, who holds a rider role, whether any rider
# account exists, and whether the admin grant path is callable by a client.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"; export PGPASSWORD="$SUPABASE_DB_PASSWORD"
LABEL="${1:-unknown}"
psql "$CONN" -X -q -v ON_ERROR_STOP=1 -v VERBOSITY=sqlstate <<SQL | tee /tmp/out.txt
begin read only;
select 'label: $LABEL';
select 'rider_self_signup_enabled: ' || coalesce((select value::text from app_settings where key='rider_self_signup_enabled'),'missing');
select 'user_roles by role/status: ' || coalesce((select string_agg(role || '/' || status || '=' || n, ', ' order by role, status)
        from (select role, status, count(*) n from user_roles group by 1,2) t),'none');
select 'riders rows: ' || (select count(*) from riders)::text;
select 'vendor_riders rows: ' || (select count(*) from vendor_riders)::text;
select 'admin_create_rider executable by authenticated: ' || coalesce(has_function_privilege('authenticated','public.admin_create_rider(text,uuid)','EXECUTE')::text,'n/a');
select 'admin_link_rider executable by authenticated: ' || coalesce(has_function_privilege('authenticated','public.admin_link_rider(uuid,uuid)','EXECUTE')::text,'n/a');
select 'admin_decide_rider executable by authenticated: ' || coalesce(has_function_privilege('authenticated','public.admin_decide_rider(uuid,text)','EXECUTE')::text,'n/a');
select 'rider_start_shift executable by authenticated: ' || coalesce(has_function_privilege('authenticated','public.rider_start_shift()','EXECUTE')::text,'n/a');
commit;
SQL
{ echo "### rider state probe: $LABEL"; echo '```'; cat /tmp/out.txt; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
