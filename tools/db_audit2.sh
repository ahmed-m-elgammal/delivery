#!/usr/bin/env bash
# Read-only. Ledger hashes vs files in this checkout, and the live signature of
# catalog_vendor_cards. READ ONLY transactions; prints names and hashes only.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
q() { psql "$CONN" -tA -v ON_ERROR_STOP=1 -c "begin read only; set local lock_timeout='2s'; $1; commit;" 2>&1 | grep -v '^BEGIN$\|^COMMIT$' || true; }
echo "== catalog_vendor_cards live"
q "select oid::regprocedure||' returns '||pg_get_function_result(oid)||' md5='||left(md5(prosrc),10)||' len='||length(prosrc) from pg_proc where proname='catalog_vendor_cards' and pronamespace='public'::regnamespace"
echo "== ledger vs main"
q "select filename||'|'||coalesce(sha256,'') from public._ci_migrations order by filename" | while IFS='|' read -r n h; do
  if [ -f "supabase/migrations/$n" ]; then
    now="$(sha256sum "supabase/migrations/$n" | cut -d' ' -f1)"
    if [ -z "$h" ]; then echo "NOHASH $n file=${now:0:12}"
    elif [ "$h" = "$now" ]; then echo "OK $n"
    else echo "MISMATCH $n ledger=${h:0:12} file=${now:0:12}"; fi
  else echo "NOFILE $n ledger=${h:0:12}"; fi
done
