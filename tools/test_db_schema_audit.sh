#!/usr/bin/env bash
# Self-test for tools/db_schema_audit.sh against a throwaway Postgres (CI runs
# it against a service container; it holds no secrets and touches no Supabase
# project). Needs DB_AUDIT_CONN pointing at an EMPTY scratch database.
# Proves: an empty database reads as EMPTY with every file pending; a seeded
# ledger reads as present with pending, unknown and drifted files; the audit
# changes nothing; and it refuses (exit 1) when the read-only guarantee is
# removed, when a write is added to the SQL, and when the database is unreachable.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${DB_AUDIT_CONN:?DB_AUDIT_CONN required (scratch database only)}"
A=tools/db_schema_audit.sh
ok() { echo "ok: $*"; }
bad() { echo "FAIL: $*" >&2; exit 1; }

out="$("$A" scratch)" || bad "empty database audit failed"
echo "$out" | grep -q 'EMPTY DATABASE: no ledger and no public tables' || bad "empty database not reported as empty"
echo "$out" | grep -q 'DOES NOT EXIST' || bad "missing ledger not reported"
ok "empty database reads as empty, ledger absent"

first="$(ls supabase/migrations | head -1)"; second="$(ls supabase/migrations | sed -n 2p)"
psql "$DB_AUDIT_CONN" -X -q -v ON_ERROR_STOP=1 <<SQL
create table public._ci_migrations(filename text primary key, applied_at timestamptz not null default now(), sha256 text);
insert into public._ci_migrations values ('$first', now(), '$(sha256sum "supabase/migrations/$first" | cut -d' ' -f1)');
insert into public._ci_migrations values ('$second', now(), 'deadbeef');
insert into public._ci_migrations values ('9999_not_on_this_checkout.sql', now(), null);
-- A role the standard list does not know. The scratch container ships only
-- postgres, which IS on the list, so without this the NON-STANDARD branch
-- never runs here and the roles section would be present but unproven.
create role audit_probe;
SQL
before="$(psql "$DB_AUDIT_CONN" -X -tA -c "select count(*), max(applied_at) from public._ci_migrations")"
out="$("$A" scratch)" || bad "seeded audit failed"
echo "$out" | grep -q 'LEDGER PRESENT: 3 recorded' || bad "ledger not read"
echo "$out" | grep -q 'IN LEDGER, NO FILE ON THIS CHECKOUT *| *1 |' || bad "unknown ledger row not reported"
echo "$out" | grep -q "$second (applied deadbeef" || bad "drift not reported"
echo "$out" | grep -q 'read-only canary: 3 writes attempted, 3 refused' || bad "canary did not run"
# Both directions of the role classification: the added role is flagged, and a
# role on the standard list is not, so the flag cannot be a constant.
echo "$out" | grep -q 'audit_probe *| *NON-STANDARD' || bad "non-standard role not flagged"
echo "$out" | grep -q 'postgres *| *standard' || bad "a standard role was not reported as standard"
ok "non-standard role flagged, standard role not"
[ "$before" = "$(psql "$DB_AUDIT_CONN" -X -tA -c "select count(*), max(applied_at) from public._ci_migrations")" ] || bad "ledger changed"
ok "seeded ledger read; pending, unknown and drifted files reported; ledger unchanged"

sed 's/begin read only;/begin;/g' "$A" > tools/_neg_audit.sh; chmod +x tools/_neg_audit.sh
if tools/_neg_audit.sh scratch >/dev/null 2>&1; then rm -f tools/_neg_audit.sh; bad "audit ran with the read-only guarantee removed"; fi
rm -f tools/_neg_audit.sh
ok "refuses to run when the read-only guarantee is removed"

cp tools/db_schema_audit.sql /tmp/_audit_sql.bak
trap 'cp /tmp/_audit_sql.bak tools/db_schema_audit.sql' EXIT
echo "select 1; update public._ci_migrations set sha256 = null;" >> tools/db_schema_audit.sql
if "$A" scratch >/dev/null 2>&1; then bad "audit ran with a write in its SQL"; fi
cp /tmp/_audit_sql.bak tools/db_schema_audit.sql
ok "refuses to run when a write is added to its SQL"

if DB_AUDIT_CONN="host=127.0.0.1 port=1 dbname=x user=x connect_timeout=2" "$A" scratch >/dev/null 2>&1; then bad "audit passed with no database"; fi
ok "fails when the database is unreachable"
echo "db_schema_audit self-test passed"
