#!/usr/bin/env bash
# The app's function surface must be the one the repo records.
#
# A migration that revokes or grants EXECUTE changes proacl and changes no row,
# so no data assertion sees it: 0134 revoked order_code(uuid) from public and
# anon, granted it to nobody, and every read of the security_invoker audit_feed
# answered 42501 for every app role while the suite was green (0231).
#
# supabase/tests/function_acl.expected is that surface as the migrations leave
# it: one line per role and function, from tools/sql/db_function_acl_dump.sql.
# This check diffs the live database against it, so a grant that moved in a
# migration fails here until the same pull request records the new end state -
# which puts the change in front of a reviewer instead of leaving it to a
# reader of the SQL to notice a revoke with no matching grant.
#
# Run it on a database built from the migrations (the marketak-test job does).
# Usage: tools/check_function_acl.sh "$DB_URL"
#        tools/check_function_acl.sh "$DB_URL" --write   record the new state
set -euo pipefail
DB_URL="${1:?database URL required}"
MODE="${2:-}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXPECTED="$ROOT/supabase/tests/function_acl.expected"
OUT="$(mktemp)"
DIFF="$(mktemp)"
trap 'rm -f "$OUT" "$DIFF"' EXIT

psql "$DB_URL" -v ON_ERROR_STOP=1 -q -t -A \
  -f "$ROOT/tools/sql/db_function_acl_dump.sql" > "$OUT"

if [ "$MODE" = "--write" ]; then
  cp "$OUT" "$EXPECTED"
  echo "recorded $(grep -vc '^--' "$OUT") grants in supabase/tests/function_acl.expected"
  exit 0
fi

if ! diff -u "$EXPECTED" "$OUT" > "$DIFF"; then
  echo "FAIL: the app's function grants are not the ones the repo records." >&2
  echo "(- is recorded in supabase/tests/function_acl.expected, + is this database)" >&2
  cat "$DIFF" >&2
  echo "If the change is meant, record it in this pull request:" >&2
  echo "  tools/check_function_acl.sh \"$DB_URL\" --write" >&2
  echo "and say in the pull request which function gained or lost EXECUTE, and why." >&2
  exit 1
fi
echo "function ACL check OK: $(grep -vc '^--' "$OUT") grants match the recorded end state"
