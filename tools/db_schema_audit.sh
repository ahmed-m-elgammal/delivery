#!/usr/bin/env bash
# Read-only look at what a database holds before a migration deploy lands on
# it: the migration ledger (or its absence) and the shape of the schema.
# Usage: tools/db_schema_audit.sh <label>      e.g. production, marketak-test
#
# Why it cannot write, and how that is checked rather than assumed:
#  1. Everything it sends is the static file tools/db_schema_audit.sql plus the
#     two probes below. Nothing is built from database content or user input;
#     the only interpolated value is the list of migration file names and
#     hashes from this checkout, passed as a quoted literal.
#  2. Lint: the SQL file may not contain a write, DDL, lock, function-call-with-
#     side-effect or session-setting keyword. This stops a careless edit.
#  3. Every psql run is one `begin read only` transaction, so the server
#     itself refuses writes. This does NOT depend on PGOPTIONS or role
#     privileges, which a connection pooler may drop.
#  4. Canary: before the audit, the same wrapper is asked to do writes that are
#     harmless even if they succeeded (temp tables, zero-row DML). Each must be
#     refused with SQLSTATE 25006. If any is accepted, or fails for another
#     reason, the script exits 1 and the audit never runs. The audit also
#     re-checks transaction_read_only itself and must print a final sentinel.
# Prints counts, names and hashes of migration files. Never row contents,
# emails or ids.
set -euo pipefail
LABEL="${1:?usage: tools/db_schema_audit.sh <label>}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SQL="$SCRIPT_DIR/db_schema_audit.sql"

fail() { echo "AUDIT REFUSED: $*" >&2; exit 1; }

# 2. lint (comments and psql display lines removed first)
lint="$(sed -e 's/--.*$//' -e '/^[[:space:]]*\\/d' "$SQL" | tr 'A-Z' 'a-z')"
if printf '%s' "$lint" | grep -Eqw 'insert|update|delete|truncate|create|alter|drop|grant|revoke|copy|merge|vacuum|analyze|reindex|cluster|refresh|comment|lock|do|call|execute|prepare|listen|notify|set|reset|nextval|setval|set_config|pg_advisory_lock|pg_advisory_xact_lock|pg_terminate_backend|pg_cancel_backend|lo_import|lo_export|lo_unlink|dblink|dblink_exec'; then
  fail "$(basename "$SQL") contains a keyword that is not read only"
fi
for m in $(grep -E '^[[:space:]]*\\' "$SQL" | awk '{print $1}' | sort -u); do
  case "$m" in '\set'|'\pset'|'\echo'|'\if'|'\else'|'\endif'|'\gset'|'\gexec') ;; *) fail "psql command $m is not on the allow list";; esac
done

# connection: DB_AUDIT_CONN is for the local self-test only; CI never sets it
if [ -n "${DB_AUDIT_CONN:-}" ]; then
  CONN="$DB_AUDIT_CONN"
else
  CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
  export PGPASSWORD="$SUPABASE_DB_PASSWORD"
fi

# 3. the only way this script talks to the database
ro_run() { # $1 = SQL text on stdin of psql, extra psql args after
  psql "$CONN" -X -q -v ON_ERROR_STOP=1 -v VERBOSITY=sqlstate "$@"
}

# 4. canary
probe() { # $1 = statement that must be refused as read-only
  local out
  if out="$(printf 'begin read only;\n%s;\ncommit;\n' "$1" | ro_run 2>&1)"; then
    fail "the read-only guarantee does not hold: this was ACCEPTED: $1"
  fi
  printf '%s' "$out" | grep -q '25006' || fail "probe failed for a reason other than read-only (not proof): $(printf '%s' "$out" | head -2 | tr '\n' ' ')"
}
probe "create temp table _audit_canary_a (x int)"
probe "create temp table _audit_canary_b as select 1 as x"
probe "create temp sequence _audit_canary_c"
echo "read-only canary: 3 writes attempted, 3 refused (SQLSTATE 25006)"

files=""
for f in "$REPO_DIR"/supabase/migrations/*.sql; do
  files="${files}$(basename "$f")|$(sha256sum "$f" | cut -d' ' -f1)"$'\n'
done

echo "=============================================================="
echo " DATABASE AUDIT: $LABEL    (read only, nothing was changed)"
echo "=============================================================="
out="$( { echo 'begin read only;'; cat "$SQL"; echo 'commit;'; } | ro_run -v VERBOSITY=default -v "files=$files" 2>&1)" || { printf '%s\n' "$out"; fail "the audit query failed; output above is partial"; }
printf '%s\n' "$out"
printf '%s' "$out" | tail -n 3 | grep -q '== audit complete' || fail "no completion sentinel; treat the output as partial"
