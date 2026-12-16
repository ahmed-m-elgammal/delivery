#!/usr/bin/env bash
# Read-only proof that a Supabase project holds exactly the migrations this
# checkout has, and nothing else. Answers one question: does the project match
# the files on this branch?
#
# Checks, in order, and every one of them fails the run:
#   1. the count of recorded migrations and the newest one
#   2. a two-way name diff: no recorded row without a file, no file without a row
#   3. every recorded hash matches the file here, the newest included
#   4. applied_at never goes backwards in file order
#   5. every public table of ours carries row level security; extension-owned
#      tables are named and left out (postgis ships public.spatial_ref_sys, which
#      carries no RLS and which no migration of ours owns)
#
# Prints file names, hashes, counts and object names only. Every statement runs
# in a READ ONLY transaction, so this is safe against production.
#
# Credentials come from the environment and are never printed:
#   SUPABASE_PROJECT_REF, SUPABASE_DB_PASSWORD, optional SUPABASE_DB_HOST.
#
# Usage:
#   SUPABASE_PROJECT_REF=<ref> SUPABASE_DB_PASSWORD=<pw> tools/verify_migrations_ledger.sh
#
# Who runs it: the "DB ledger verify" workflow, against the test project by
# default and against production when its target input says prod. Run it by hand
# after any apply you want proof of.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
cd "$ROOT"

: "${SUPABASE_PROJECT_REF:?SUPABASE_PROJECT_REF env var required}"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

bad=0
fail() { echo "FAIL: $*"; bad=1; }

# -q keeps psql from echoing BEGIN and COMMIT, and the exit status is kept so a
# query that errors fails the run instead of reading as an empty answer.
q() {
  local out rc=0
  out="$(psql "$CONN" -tA -q -v ON_ERROR_STOP=1 -c "begin read only; $1; commit;" 2>&1)" || rc=$?
  printf '%s\n' "$out" | sed -e '/^BEGIN$/d' -e '/^COMMIT$/d'
  return "$rc"
}

echo "== project"
echo "ref: ${SUPABASE_PROJECT_REF}"
echo "connected to $(printf '%s' "$CONN" | sed -e 's/ password=[^ ]*//')"

echo "== 1. count and newest"
recorded="$(q "select count(*) || '|' || coalesce(max(filename), 'none') from public._ci_migrations")"
echo "recorded: ${recorded%%|*} migrations, newest ${recorded##*|}"

echo "== 2. the ledger and the checkout agree, both ways"
q "select filename from public._ci_migrations order by filename" > "$tmp/ledger.txt"
( cd supabase/migrations && ls *.sql | sort ) > "$tmp/files.txt"
if diff -u "$tmp/files.txt" "$tmp/ledger.txt" > "$tmp/names.diff"; then
  echo "names: every file recorded, every row has a file ($(wc -l < "$tmp/files.txt" | tr -d ' ') files)"
else
  fail "the ledger and the checkout disagree (< on this checkout, > in the ledger)"
  sed -n '3,40p' "$tmp/names.diff"
fi

echo "== 3. every hash matches the file here"
q "select filename || ' ' || coalesce(sha256, '') from public._ci_migrations order by filename" > "$tmp/hashes.txt"
mismatch=0
nohash=0
while read -r name hash; do
  [ -n "$name" ] || continue
  [ -f "supabase/migrations/$name" ] || continue
  if [ -z "$hash" ]; then
    echo "NO HASH $name"
    nohash=$((nohash + 1))
    continue
  fi
  now="$(sha256sum "supabase/migrations/$name" | cut -d' ' -f1)"
  if [ "$hash" != "$now" ]; then
    echo "HASH MISMATCH $name ledger=${hash:0:12} file=${now:0:12}"
    mismatch=$((mismatch + 1))
  fi
done < "$tmp/hashes.txt"
checked="$(wc -l < "$tmp/hashes.txt" | tr -d ' ')"
echo "hashes: $((checked - mismatch - nohash)) of $checked match"
[ "$mismatch" -eq 0 ] || fail "$mismatch migrations changed after they were recorded"
[ "$nohash" -eq 0 ] || fail "$nohash recorded migrations carry no hash"

echo "== 4. applied in file order"
back="$(q "select count(*) from (
  select applied_at, lag(applied_at) over (order by filename) as prev
  from public._ci_migrations) t
where prev is not null and applied_at < prev")"
echo "out of order: $back"
[ "$back" = "0" ] || fail "$back rows were applied out of file order"

echo "== 5. every public table carries RLS"
# Extension-owned relations are excluded the way tools/verify_dump_supabase.sh
# excludes them: postgis creates public.spatial_ref_sys, it carries no RLS, and
# no migration of ours owns it. They are printed so nothing is excluded quietly.
ext="$(q "select coalesce(string_agg(c.relname, ', ' order by c.relname), 'none')
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
  and exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype = 'e')")"
echo "extension-owned tables (not counted): $ext"
norls="$(q "select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity
  and not exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype = 'e')")"
echo "public tables without RLS: $norls"
[ "$norls" = "0" ] || fail "$norls public tables have no row level security"

echo
if [ "$bad" -ne 0 ]; then
  echo "LEDGER VERIFY: FAILED on ${SUPABASE_PROJECT_REF}"
  exit 1
fi
echo "LEDGER VERIFY: OK on ${SUPABASE_PROJECT_REF}, ${recorded%%|*} migrations recorded, newest ${recorded##*|}, every hash matches this checkout"
