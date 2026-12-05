#!/usr/bin/env bash
# Executes the suite runner's privilege snapshot and reset against a migrated
# database. tools/test_db_test_runner.sh only reads the SQL the runner emits;
# this runs it, so a reset that cannot do what it says fails in the db job
# instead of in the marketak-test job.
#
# Four cases, all inside one rolled-back transaction:
#   1. a grant on a migration table (what 47 test files do) is undone;
#   2. a grant on an object a test file created (a helper function) survives,
#      and the next file can still call it as authenticated;
#   3. a grant a file removed is handed back;
#   4. the reset runs twice in the same session, which is what the runner does
#      (it emits the file after every test file, 80 times);
#   5. the reset's own check fires when a difference survives it.
#
# Usage: tools/test_db_privilege_reset.sh "postgresql://user@host/db"
set -euo pipefail
DB_URL="${1:?database URL required}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SQL="$ROOT/tools/sql"
fail() { echo "FAIL: $*" >&2; exit 1; }
run() { psql "$DB_URL" -v ON_ERROR_STOP=1 -qtA; }

out="$(run <<EOF
begin;
\i $SQL/db_test_privilege_snapshot.sql
create or replace function t_reset_probe(p text) returns text language sql as \$f\$ select p \$f\$;
grant execute on function t_reset_probe(text) to authenticated;
grant truncate on users to anon;
revoke select on users from authenticated;
\i $SQL/db_test_privilege_reset.sql
\i $SQL/db_test_privilege_reset.sql
select 'second reset in the same session=ok';
select 'helper survives=' || has_function_privilege('authenticated', 't_reset_probe(text)', 'execute');
select 'widening undone=' || (not has_table_privilege('anon', 'users', 'truncate'));
select 'removed grant restored=' || has_table_privilege('authenticated', 'users', 'select');
set role authenticated;
select 'next file can call it=' || t_reset_probe('ok');
reset role;
rollback;
EOF
)"

grep -qx 'second reset in the same session=ok' <<< "$out" \
  || fail "the reset cannot run twice in one session: $(grep 'second reset' <<< "$out")"
grep -qx 'helper survives=true' <<< "$out" \
  || fail "the reset revoked a grant on an object a test file created: $(grep 'helper survives' <<< "$out")"
grep -qx 'widening undone=true' <<< "$out" \
  || fail "the reset left a grant on a migration table: $(grep 'widening undone' <<< "$out")"
grep -qx 'removed grant restored=true' <<< "$out" \
  || fail "the reset did not hand back a grant a file removed: $(grep 'removed grant' <<< "$out")"
grep -qx 'next file can call it=ok' <<< "$out" \
  || fail "the next file cannot call the helper: $(grep 'next file' <<< "$out")"

# case 4: with the restore loops removed the difference survives, and the
# reset's own check has to stop the suite with the role and object named
PROBE="$(mktemp)"
trap 'rm -f "$PROBE"' EXIT
python3 - "$SQL/db_test_privilege_reset.sql" "$PROBE" <<'PY'
import re, sys
src = open(sys.argv[1]).read()
# keep everything except the two restore loops
src = re.sub(r"do \$reset\$.*?end \$reset\$;", "", src, flags=re.S)
open(sys.argv[2], "w").write(src)
PY
err="$(run <<EOF 2>&1
begin;
\i $SQL/db_test_privilege_snapshot.sql
grant truncate on users to anon;
\i $PROBE
rollback;
EOF
)" && fail "the reset's self-check did not fire on a difference it could not close"
grep -q 'privilege reset did not restore' <<< "$err" \
  || fail "the reset stopped without naming what was left: $err"
grep -q 'anon TRUNCATE table on users' <<< "$err" \
  || fail "the reset's message does not name the role and object: $err"

echo "privilege reset OK: migration grants restored, test-created grants kept, self-check fires"
