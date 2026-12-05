#!/usr/bin/env bash
# Read-only look at the Supabase test project: which tables the realtime
# publication actually carries, and whether the replica identity Realtime needs
# is set on them.
#
# Realtime only delivers changes for tables in the supabase_realtime
# publication (0038 puts orders and order_events in it, 0050 puts order_parts
# in it). A table missing here means every subscription on it stays silent, and
# no client-side bug can explain it. Prints table names only, never rows.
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
    echo "refusing to read: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$' || true; }

published="$(q "select tablename from pg_publication_tables where pubname = 'supabase_realtime' order by 1" | paste -sd, -)"
echo "realtime publication: ${published:-empty}"

missing=""
for t in orders order_events order_parts; do
  case ",$published," in
    *",$t,"*) ;;
    *) missing="$missing $t" ;;
  esac
done
if [ -n "$missing" ]; then
  echo "MISSING from the publication:$missing"
else
  echo "all three tables the screens subscribe to are published"
fi

echo "== publication flags"
q "select 'insert='||pubinsert||' update='||pubupdate||' delete='||pubdelete||' truncate='||pubtruncate
     from pg_publication where pubname = 'supabase_realtime'"

echo "== replication slots"
q "select slot_name||' plugin='||coalesce(plugin,'-')||' type='||slot_type
       ||' active='||active
       ||' restart='||coalesce(restart_lsn::text,'none')
       ||' flush='||coalesce(confirmed_flush_lsn::text,'none')
     from pg_replication_slots order by 1"

q "select c.relname||' replica identity: '||case c.relreplident
       when 'd' then 'default (primary key)'
       when 'f' then 'full'
       when 'n' then 'nothing'
       when 'i' then 'index' end
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname in ('orders','order_events','order_parts')
    order by 1"
