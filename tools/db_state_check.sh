#!/usr/bin/env bash
# Read-only: the accept of order af107049, its notification rows and their delivery.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$' || true; }
O="(select id from orders where id::text like 'af107049%')"
echo "== now"; q "select to_char(now(),'HH24:MI:SS')||' utc'"
echo "== order derived"; q "select 'derived='||coalesce(derived_status,'null') from orders where id = $O"
echo "== parts"; q "select left(p.id::text,8)||' vendor='||left(p.vendor_id::text,8)||' status='||p.status_code from order_parts p where p.order_id = $O order by p.id"
echo "== events"; q "select to_char(e.at,'HH24:MI:SS')||' '||e.status_code||' part='||left(coalesce(e.part_id::text,'-'),8) from order_events e where e.order_id = $O order by e.at"
echo "== notifications"; q "select coalesce(string_agg(status_code||' state='||delivery_state||' created='||to_char(created_at,'HH24:MI:SS')||' sent='||coalesce(to_char(sent_at,'HH24:MI:SS'),'-'),' | ' order by created_at),'none') from notifications where order_id = $O"
echo "== notification count"; q "select count(*) from notifications where order_id = $O"
echo "== net responses"; q "select coalesce(string_agg(to_char(created,'HH24:MI:SS')||' http='||status_code||' '||left(coalesce(content::text,''),90),' | ' order by created),'none') from net._http_response where created > now() - interval '30 minutes'"
echo "== tokens"; q "select coalesce(string_agg(left(user_id::text,8)||' seen='||to_char(last_seen_at,'HH24:MI:SS'),' | ' order by last_seen_at),'none') from device_tokens where user_id = (select customer_id from orders where id = $O)"
