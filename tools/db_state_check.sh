#!/usr/bin/env bash
# Read-only final read: order af107049-43db-40f0-85f2-dd966517018d
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$' || true; }
O="'af107049-43db-40f0-85f2-dd966517018d'"
echo "== now"; q "select to_char(now(),'HH24:MI:SS')||' utc'"
echo "== derived"; q "select 'derived='||coalesce(derived_status,'null') from orders where id = $O"
echo "== events"; q "select to_char(e.at,'HH24:MI:SS')||' '||e.status_code||' part='||left(coalesce(e.part_id::text,'-'),8)||' role='||coalesce(e.actor_role,'-') from order_events e where e.order_id = $O order by e.at"
echo "== notifications (full rows)"; q "select coalesce(string_agg(to_jsonb(n)::text,' || ' order by n.created_at),'none') from notifications n where n.order_id = $O"
echo "== notification count"; q "select count(*) from notifications where order_id = $O"
echo "== net responses since 05:30 utc"; q "select coalesce(string_agg(to_char(created,'HH24:MI:SS')||' http='||status_code||' '||left(coalesce(content::text,''),200),' | ' order by created),'none') from net._http_response where created > '2026-12-05 05:30:00+00'"
echo "== tokens"; q "select coalesce(string_agg(left(user_id::text,8)||' '||platform||' seen='||to_char(last_seen_at,'HH24:MI:SS'),' | ' order by last_seen_at),'none') from device_tokens where user_id = (select customer_id from orders where id = $O)"
