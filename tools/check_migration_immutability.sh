#!/usr/bin/env bash
# Every migration file must still be the file that landed, so a recorded
# migration cannot be edited behind the ledger's back.
#
# Why. A migration the ledger recorded is never re-applied, so editing it after
# it landed leaves the database on the older text while the file says something
# else, and every test after it measures a schema that is not the one in the
# repo. tools/apply_migrations_supabase.sh catches exactly that for the rows
# public._ci_migrations recorded a sha256 for.
#
# What this covers that the ledger cannot. Rows applied before the drift guard
# existed carry no hash (56 of them on 6 Dec 2026) and the applier could only
# print a note about them. This check needs no database and no secret: a file's
# landed text is the blob at the commit that first brought it into the
# first-parent history of the commit being checked, which on a pull request is
# main's tip. So it covers every migration in the tree, hashed or not, and it
# runs on every pull request, including fork PRs.
#
# --print-hashes prints "<file> <sha256>" for every migration, using the landed
# blob wherever the file has landed. tools/apply_migrations_supabase.sh
# backfills the ledger from this, never from the working tree, so a backfill
# cannot bless an edit.
#
# Usage: tools/check_migration_immutability.sh                 check this tree
#        tools/check_migration_immutability.sh --print-hashes  for the backfill
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
MODE="${1:-}"

# Migrations that were edited after they landed, before this check existed.
# Each one is a finding, not a style: the shared project may hold the older
# text, and the ledger has no hash for it either way. An entry here must say
# what changed and what closes it, and it stays until the ledger records the
# current file.
#
#   0013_fee_engine.sql
#     landed in d8a4c22f (#1, 3 Dec), edited in cb51a9d7 (#2, 3 Dec): the
#     per-distance multi-vendor leg went from "per-km rate on the gap beyond
#     the free gap" to "per-km rate on the whole gap". Functional, not a
#     comment. The ledger row has no sha256 (applied before the guard), so
#     nothing has ever compared the project's fee engine to this file.
#     Closes with: tools/db_reapply.sh re-applying 0013 (add it to that
#     script's allow-list pinned to the current blob), then remove this entry.
KNOWN_POST_LANDING_EDITS=(
  "0013_fee_engine.sql"
)
known() {
  local f
  for f in "${KNOWN_POST_LANDING_EDITS[@]}"; do [ "$f" = "$1" ] && return 0; done
  return 1
}

if [ "$(git rev-parse --is-shallow-repository)" = "true" ]; then
  echo "FAIL: this checkout has no history (a shallow clone), so the file that landed cannot be read." >&2
  echo "Check out with actions/checkout fetch-depth: 0." >&2
  exit 1
fi

drift=""
checked=0
new=0
while IFS= read -r f; do
  name="$(basename "$f")"
  landed="$(git log --first-parent --diff-filter=A --format=%H -- "$f" | tail -1)"
  if [ -z "$landed" ]; then
    # this branch's own migration: nothing has landed yet, so nothing to compare
    new=$((new + 1))
    [ "$MODE" = "--print-hashes" ] && printf '%s %s\n' "$name" "$(sha256sum "$f" | cut -d' ' -f1)"
    continue
  fi
  at_landing="$(git show "$landed:$f" | sha256sum | cut -d' ' -f1)"
  if [ "$MODE" = "--print-hashes" ]; then
    if known "$name"; then
      # the ledger records what the repo holds now: the repair is a re-apply,
      # and it does not edit the ledger, so recording the landed hash would
      # leave a mismatch this check would report forever
      printf '%s %s\n' "$name" "$(sha256sum "$f" | cut -d' ' -f1)"
    else
      printf '%s %s\n' "$name" "$at_landing"
    fi
    continue
  fi
  checked=$((checked + 1))
  now="$(sha256sum "$f" | cut -d' ' -f1)"
  [ "$now" = "$at_landing" ] && continue
  if known "$name"; then
    echo "known: $name was edited after it landed (${landed:0:8}) and is listed in KNOWN_POST_LANDING_EDITS"
  else
    drift="${drift}  ${name}: landed ${at_landing:0:12} in ${landed:0:8}, file now ${now:0:12}"$'\n'
  fi
done < <(find supabase/migrations -maxdepth 1 -name '*.sql' | LC_ALL=C sort -V)

if [ "$MODE" = "--print-hashes" ]; then
  exit 0
fi

if [ -n "$drift" ]; then
  echo "MIGRATION EDITED AFTER IT LANDED: these files changed after main took them, and the ledger never re-applies a recorded file:"
  printf '%s' "$drift"
  echo "The database holds the older text, so every test after it is measuring a schema the repo does not have."
  echo "Put the change in a NEW migration number. If the file is already applied and the change is a fix that must reach the database, see tools/db_reapply.sh."
  exit 1
fi
echo "OK: $checked migrations are the files that landed, $new added by this branch"
