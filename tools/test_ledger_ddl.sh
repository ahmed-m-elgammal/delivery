#!/usr/bin/env bash
# Proves the applier's ledger DDL on an EMPTY database, the case production
# will hit first and the test project never does (its ledger already exists
# with RLS on and sha256 present, so every run there takes the skip branch).
#
# The DDL is not copied: it is ledger_ddl_sql from tools/ledger_ddl.sh, the
# same function tools/apply_migrations_supabase.sh sources and pipes to psql.
#
#   1. fresh database, run the block: _ci_migrations must exist with
#      relrowsecurity = true and a sha256 column, and exactly the two ALTERs
#      (enable row level security, add column) must have been issued.
#   2. run it again: it must issue NO ALTER. An event trigger on
#      ddl_command_start counts them, so a missing guard cannot hide behind a
#      correct end state.
#   3. run it a third time while another session holds ACCESS SHARE on the
#      ledger (what a pg_dump does) under a 2s lock_timeout: it must not wait.
#   4. negative controls: the same checks must FAIL, naming the state they
#      found, on a block with the RLS statement removed and on a block with
#      the guards removed. A test that cannot fail proves nothing.
#
# Usage: tools/test_ledger_ddl.sh "host=localhost port=5432 dbname=postgres user=postgres password=postgres"
# The role needs CREATEDB and superuser (event triggers). It creates and drops
# databases named ledger_ddl_test_*; it never touches the database it connects to.
set -uo pipefail
ADMIN="${1:?usage: test_ledger_ddl.sh <libpq connection string to an admin database>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/ledger_ddl.sh"

PSQL=(psql -v ON_ERROR_STOP=1 -q -tA --no-psqlrc)
q() { "${PSQL[@]}" "$1" -c "$2"; }

# conn_for <db>: the admin string with dbname swapped
conn_for() { printf '%s' "$ADMIN" | sed -E "s/dbname=[^ ]+/dbname=$1/"; }

# apply_ledger <conn> <sed script or empty> [extra PGOPTIONS]
apply_ledger() {
  local conn="$1" mut="$2" opts="${3:-}"
  { printf 'begin;\n'; if [ -n "$mut" ]; then ledger_ddl_sql | sed -E "$mut"; else ledger_ddl_sql; fi; printf 'commit;\n'; } \
    | PGOPTIONS="$opts" "${PSQL[@]}" "$conn" 2>&1
}

alters() { q "$1" "select count(*) from ddl_probe.log"; }
state() {
  q "$1" "select 'table_exists=' || (to_regclass('public._ci_migrations') is not null)
    || ' relrowsecurity=' || coalesce((select relrowsecurity::text from pg_class where oid = to_regclass('public._ci_migrations')), 'n/a')
    || ' sha256_column=' || exists (select 1 from pg_attribute where attrelid = to_regclass('public._ci_migrations') and attname = 'sha256' and not attisdropped)"
}

# run_case <label> <sed mutation or empty>: prints FAIL lines and returns 1 on any broken expectation
run_case() {
  local label="$1" mut="$2" db="ledger_ddl_test_$$_$RANDOM" conn rc=0 out n st
  q "$ADMIN" "create database $db" >/dev/null || { echo "FAIL [$label]: cannot create database $db" >&2; return 1; }
  conn="$(conn_for "$db")"
  q "$conn" "create schema ddl_probe;
    create table ddl_probe.log (tag text, at timestamptz default now());
    create function ddl_probe.note() returns event_trigger language plpgsql as \$f\$ begin insert into ddl_probe.log(tag) values (tg_tag); end \$f\$;
    create event trigger ddl_probe_alter on ddl_command_start when tag in ('ALTER TABLE') execute function ddl_probe.note();" >/dev/null \
    || { echo "FAIL [$label]: cannot install the ALTER probe" >&2; rc=1; }

  # 1. first run on an empty database
  if ! out="$(apply_ledger "$conn" "$mut")"; then echo "FAIL [$label]: first run errored: $out" >&2; rc=1; fi
  st="$(state "$conn")"
  case "$st" in
    *"relrowsecurity=true"*) ;;
    *) echo "FAIL [$label]: after the first run on an empty database the ledger does not have row level security on: $st" >&2; rc=1 ;;
  esac
  case "$st" in
    *"sha256_column=true"*) ;;
    *) echo "FAIL [$label]: after the first run on an empty database the ledger has no sha256 column: $st" >&2; rc=1 ;;
  esac
  n="$(alters "$conn")"
  [ "$n" = "2" ] || { echo "FAIL [$label]: the first run issued $n ALTER TABLE statements on a new ledger, expected 2 (enable row level security, add column sha256); state: $st" >&2; rc=1; }

  # 2. second run must be silent
  q "$conn" "truncate ddl_probe.log" >/dev/null
  if ! out="$(apply_ledger "$conn" "$mut")"; then echo "FAIL [$label]: second run errored: $out" >&2; rc=1; fi
  n="$(alters "$conn")"
  [ "$n" = "0" ] || { echo "FAIL [$label]: the second run issued $n ALTER TABLE statements, expected 0: the guard is not skipping an already-correct ledger (each ALTER asks for ACCESS EXCLUSIVE, the lock a pg_dump blocks)" >&2; rc=1; }
  st="$(state "$conn")"
  case "$st" in *"relrowsecurity=true"*"sha256_column=true"*) ;; *) echo "FAIL [$label]: state after the second run: $st" >&2; rc=1 ;; esac

  # 3. a concurrent reader (pg_dump holds ACCESS SHARE) must not stall the third run
  "${PSQL[@]}" "$conn" -c "begin; lock table public._ci_migrations in access share mode; select pg_sleep(6); commit;" >/dev/null 2>&1 &
  local holder=$!
  sleep 1
  if ! out="$(apply_ledger "$conn" "$mut" "-c lock_timeout=2s")"; then
    echo "FAIL [$label]: the third run, with another session holding ACCESS SHARE on the ledger, did not finish inside a 2s lock_timeout: $out" >&2; rc=1
  fi
  wait "$holder" 2>/dev/null

  q "$ADMIN" "drop database $db with (force)" >/dev/null 2>&1
  return $rc
}

fail=0

echo "== real block (ledger_ddl_sql from tools/ledger_ddl.sh) =="
if run_case real ""; then echo "ok: fresh ledger gets RLS + sha256 with exactly 2 ALTERs, rerun issues none, no lock wait behind a reader"; else fail=1; fi

# negative controls: each mutant must be caught, and caught with the message that names the state
expect_caught() {
  local label="$1" mut="$2" needle="$3" err
  echo "== negative control: $label =="
  if err="$(run_case "$label" "$mut" 2>&1 >/dev/null)"; then
    echo "FAIL: the test did NOT fail on a block with $label, so it proves nothing" >&2; fail=1
  elif ! printf '%s' "$err" | grep -qF "$needle"; then
    echo "FAIL: the test failed on $label but not with the expected message ($needle). It said: $err" >&2; fail=1
  else
    echo "ok: caught -> $(printf '%s' "$err" | head -1)"
  fi
}
expect_caught "RLS statement removed" 's/alter table public._ci_migrations enable row level security;/null;/' "does not have row level security on: table_exists=true relrowsecurity=false"
expect_caught "guards removed (ALTERs run every time)" 's/if rls_on is not true then/if true then/; s/if not has_col then/if true then/; s/add column sha256 text/add column if not exists sha256 text/' "the second run issued 2 ALTER TABLE statements, expected 0"

[ "$fail" = 0 ] && echo "ledger DDL test passed" || { echo "ledger DDL test FAILED" >&2; exit 1; }
