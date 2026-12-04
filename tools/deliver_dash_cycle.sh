#!/usr/bin/env bash
# The rider side of the dashboards cycle (web/scripts/dashboards-cycle.mts).
#
# The dashboards have no rider screens yet: nothing in the app puts a rider
# online, and order status only moves through an order_events row (0026 checks
# the step and the role, and clients cannot insert one). So the cycle's
# delivery leg runs here, against the test project, with the same guards as the
# seed and cleanup scripts.
#
# Usage:
#   tools/deliver_dash_cycle.sh online <rider-user-id>
#   tools/deliver_dash_cycle.sh deliver <order-id> <part-id> <rider-user-id>
#
# deliver walks the part through picked_up, on_the_way and delivered as the
# rider in one transaction. Migration 0060 writes the cash ledger from that
# delivered event; the rows it wrote are printed so the cycle can assert them.
# Nothing is invented here: the events go through the same triggers the app's
# own writes go through, and the ledger is written by the database, not by this
# script.
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" \
  "${SUPABASE_DB_PASSWORD:?missing}"
[ "${CYCLE_TEST_OK:-}" = "yes" ] || {
  echo "refusing to act: set CYCLE_TEST_OK=yes, and only for the test project"
  exit 1
}
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
base="${SUPABASE_URL%/}"
url_host="${base#*://}"
url_host="${url_host%%/*}"
case "$url_host" in
  "${SUPABASE_PROJECT_REF}.supabase.co"|"${SUPABASE_PROJECT_REF}.supabase.in") ;;
  *)
    echo "refusing to act: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac

CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

case "${1:-}" in
  online)
    rider="${2:?usage: deliver_dash_cycle.sh online <rider-user-id>}"
    found="$(psql "$CONN" -tA -v rid="$rider" <<'SQL'
select count(*) from public.riders where user_id = :'rid'::uuid;
SQL
)"
    [ "$found" = "1" ] || { echo "online: no riders row for that user"; exit 1; }
    psql "$CONN" -v ON_ERROR_STOP=1 -q -v rid="$rider" <<'SQL'
update public.riders set is_online = true where user_id = :'rid'::uuid;
SQL
    echo "rider ${rider} is online"
    ;;
  deliver)
    order="${2:?usage: deliver_dash_cycle.sh deliver <order-id> <part-id> <rider-user-id>}"
    part="${3:?usage: deliver_dash_cycle.sh deliver <order-id> <part-id> <rider-user-id>}"
    rider="${4:?usage: deliver_dash_cycle.sh deliver <order-id> <part-id> <rider-user-id>}"
    ready="$(psql "$CONN" -tA -v pid="$part" -v rid="$rider" <<'SQL'
select count(*) from public.order_parts
 where id = :'pid'::uuid and rider_id = :'rid'::uuid
   and delivery_mode = 'platform_riders' and status_code = 'ready';
SQL
)"
    [ "$ready" = "1" ] || { echo "deliver: the part is not ready and assigned to this rider"; exit 1; }
    psql "$CONN" -v ON_ERROR_STOP=1 -q -v oid="$order" -v pid="$part" -v rid="$rider" <<'SQL'
begin;
insert into public.order_events (order_id, part_id, status_code, actor_id, actor_role) values
  (:'oid'::uuid, :'pid'::uuid, 'picked_up', :'rid'::uuid, 'rider'),
  (:'oid'::uuid, :'pid'::uuid, 'on_the_way', :'rid'::uuid, 'rider'),
  (:'oid'::uuid, :'pid'::uuid, 'delivered', :'rid'::uuid, 'rider');
select entry_type, account_type, amount
  from public.ledger_entries where order_id = :'oid'::uuid order by id;
commit;
SQL
    echo "rider ${rider} delivered order ${order} (part ${part})"
    ;;
  *)
    echo "usage: deliver_dash_cycle.sh online <rider-user-id>"
    echo "       deliver_dash_cycle.sh deliver <order-id> <part-id> <rider-user-id>"
    exit 2
    ;;
esac
