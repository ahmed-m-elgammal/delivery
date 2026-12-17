#!/usr/bin/env bash
# PRODUCTION Realtime emission probe. One run, bounded, self-restoring.
#
# What it does, in order:
#   1. reads the baseline: current WAL position, every replication slot's
#      confirmed_flush_lsn, publication membership and replica identity;
#   2. picks ONE seeded, already-finished order (status delivered/cancelled,
#      oldest created_at) and remembers its exact updated_at;
#   3. bumps that single column on that single row by one second
#      (session_replication_role = replica, so no user trigger runs and no
#      notification, push or cascade can fire);
#   4. waits, then re-reads the WAL position and the slot's confirmed_flush_lsn.
#      A slot that moves past the write proves Realtime consumed the change;
#   5. restores the original updated_at value exactly, again with user triggers
#      off, and prints the row again so the restore is visible in the log.
#
# It never inserts a row, never touches an order's status, parts, items or
# events, and touches nothing else in the schema.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${SUPABASE_PROJECT_REF:?}"; : "${SUPABASE_DB_PASSWORD:?}"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"; export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -X -q -t -A -v ON_ERROR_STOP=1 -v VERBOSITY=sqlstate -c "$1"; }
say() { echo "---- $*"; }

say "baseline"
q "select 'orders: ' || count(*)::text || ' rows, statuses: ' || coalesce(string_agg(distinct coalesce(derived_status,'null'), ','),'-') from public.orders" || true
q "select 'wal_lsn=' || pg_current_wal_lsn()"
q "select 'slot ' || slot_name || ' active=' || active || ' confirmed_flush=' || coalesce(confirmed_flush_lsn::text,'-') from pg_replication_slots order by slot_name" || echo "slot read failed"
q "select 'walsender ' || application_name || ' ' || state from pg_stat_replication" || true
q "select 'publication ' || pubname || ' -> ' || schemaname || '.' || tablename from pg_publication_tables where schemaname='public' order by tablename" || true
q "select 'orders columns: ' || string_agg(column_name, ',' order by ordinal_position) from information_schema.columns where table_schema='public' and table_name='orders'" || true
q "select 'orders replica identity=' || c.relreplident::text from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname='orders'" || true

ROW="$(q "select id::text || '|' || created_at::text || '|' || updated_at::text from public.orders where cancelled_at is not null order by created_at asc limit 1")"
[ -n "$ROW" ] || { echo "::error::no finished seeded order found; nothing changed"; exit 1; }
ID="${ROW%%|*}"; ORIG="${ROW##*|}"
say "target order $ID  created/updated_at: $ROW"
say "original updated_at: $ORIG"

restore() {
  say "restore"
  q "begin; set local session_replication_role = replica; update public.orders set updated_at = '$ORIG'::timestamptz where id = '$ID'; commit;" \
    || { echo "::error::RESTORE FAILED for order $ID - set updated_at back to $ORIG by hand"; return 1; }
  q "select 'restored row: ' || id::text || ' created=' || created_at::text || ' updated_at=' || updated_at::text from public.orders where id='$ID'"
}
trap restore EXIT

say "bump"
q "begin; set local session_replication_role = replica; update public.orders set updated_at = updated_at + interval '1 second' where id = '$ID'; commit;" \
  || { echo "::error::the bump was refused (see SQLSTATE above); nothing was changed"; exit 1; }
q "select 'bumped row: ' || id::text || ' updated_at=' || updated_at::text from public.orders where id='$ID'"

for i in 1 2 3 4 5 6; do
  sleep 3
  AFTER="$(q "select pg_current_wal_lsn() || '|' || coalesce((select confirmed_flush_lsn::text from pg_replication_slots order by slot_name limit 1),'-')")"
  say "t+$((i*3))s wal|slot_confirmed = $AFTER"
done
q "select 'final slots: ' || string_agg(slot_name || ' active=' || active || ' confirmed=' || coalesce(confirmed_flush_lsn::text,'-'), ' ; ') from pg_replication_slots" || true
