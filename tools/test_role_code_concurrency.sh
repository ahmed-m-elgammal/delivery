#!/usr/bin/env bash
# Concurrency test: two people redeeming the same single-use access code at the
# same instant (0204).
# Usage: tools/test_role_code_concurrency.sh "<psql connection string or URL>"
# Needs migrations applied. Self-contained fixtures, prefix fb210000.
#
# What it proves, round after round:
#   * exactly one of the two sessions is approved. Never both, never neither;
#   * the loser is refused with role:code_unusable, not with a deadlock, a
#     duplicate key or a raw constraint error;
#   * used_count is 1 and there is exactly one redemption row.
#
# Why it can fail without the row lock: redeem_role_code() reads the code with
# FOR UPDATE. Without it both sessions read used_count = 0, both pass the check,
# and both write a redemption - the primary key on (code_id, user_id) would not
# stop that, because the two people are different users.
set -uo pipefail
DB="${1:?database URL required}"
ROUNDS="${ROUNDS:-5}"
W="${TMPDIR:-/tmp}/role_code_conc_$$"
mkdir -p "$W"
q() { psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1"; }

must() {
  local out
  if ! out=$(psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "$1" 2>&1); then
    echo "FIXTURE ERROR: $out"; exit 1
  fi
}

# Skip cleanly on a database that predates 0204, the way the promo and menu
# budget checks do, so an older branch does not fail on this file.
if [ "$(q "select to_regprocedure('public.redeem_role_code(text)') is not null")" != "t" ]; then
  echo "SKIP: redeem_role_code does not exist on this database"
  exit 0
fi

BASE=$(( ($(date +%s) % 100000) * 100 ))
id() { printf 'fb210000-0000-4000-8000-%012d' "$((BASE + $1))"; }
ADM=$(id 1); A=$(id 2); B=$(id 3)

cleanup() { rm -rf "$W"; }
trap cleanup EXIT

must "insert into auth.users (id) values ('$ADM'),('$A'),('$B') on conflict (id) do nothing"
must "insert into users (id, auth_provider, display_name, email, phone) values
      ('$ADM','google','Code Race Admin','code-race-a@example.test','01000009101'),
      ('$A','google','Code Race One','code-race-1@example.test','01000009102'),
      ('$B','google','Code Race Two','code-race-2@example.test','01000009103')
      on conflict (id) do update set email = excluded.email"
must "insert into user_roles (user_id, role, status, decided_at) values ('$ADM','admin','approved', now())
      on conflict (user_id, role) do update set status = 'approved'"
must "delete from user_roles where user_id in ('$A','$B') and role = 'rider'"
must "delete from riders where user_id in ('$A','$B')"

fail=0
for round in $(seq 1 "$ROUNDS"); do
  # each round starts from two plain customers: an account that already holds
  # the role would answer already_a_rider and no round would test the lock
  must "delete from user_roles where user_id in ('$A','$B') and role = 'rider'"
  must "delete from riders where user_id in ('$A','$B')"
  note="race-$BASE-$round"
  code=$(psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "
    select set_config('request.jwt.claims', '{\"sub\":\"$ADM\"}', false);
    select admin_create_role_code(1, now() + interval '1 hour', '$note');" | tail -1)
  if [ -z "$code" ]; then
    echo "FIXTURE ERROR: round $round made no code"; exit 1
  fi

  # Two real sessions, started together, each one statement: the code is the
  # only thing they contend on. Each records when it started and finished, so
  # the round can prove the two actually overlapped: a round that ran them one
  # after the other would pass every other assertion without testing the lock.
  for who in "$A" "$B"; do
    (
      date +%s%N >"$W/$who.start"
      psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "
        select set_config('request.jwt.claims', '{\"sub\":\"$who\"}', false);
        select redeem_role_code('$code');" >"$W/$who.out" 2>&1
      echo "$?" >"$W/$who.status"
      date +%s%N >"$W/$who.end"
    ) &
  done
  wait

  approved=0
  refused=0
  for who in "$A" "$B"; do
    status=$(cat "$W/$who.status" 2>/dev/null || echo 1)
    # the whole answer, not its last line: psql prints the ERROR first and the
    # CONTEXT after it, so the refusal code is never on the last line
    out=$(cat "$W/$who.out" 2>/dev/null || true)
    if [ "$status" = "0" ] && [ "$(printf '%s' "$out" | tail -1)" = "approved" ]; then
      approved=$((approved + 1))
    elif [ "$status" != "0" ] && printf '%s' "$out" | grep -q 'role:code_unusable'; then
      refused=$((refused + 1))
    else
      echo "ROUND $round: $who answered status=$status, and it is neither an" \
           "approval nor a role:code_unusable refusal"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
    fi
  done

  # did the two sessions overlap at all? Without this the round proves nothing
  a_start=$(cat "$W/$A.start" 2>/dev/null || echo 0)
  a_end=$(cat "$W/$A.end" 2>/dev/null || echo 0)
  b_start=$(cat "$W/$B.start" 2>/dev/null || echo 0)
  b_end=$(cat "$W/$B.end" 2>/dev/null || echo 0)
  overlapped=no
  if [ "$a_start" -lt "$b_end" ] && [ "$b_start" -lt "$a_end" ]; then
    overlapped=yes
  fi

  used=$(q "select used_count from role_codes where note = '$note'")
  rows=$(q "select count(*) from role_code_redemptions r
              join role_codes c on c.id = r.code_id where c.note = '$note'")

  # printed every round, so a green log shows the figures instead of implying them
  echo "ROUND $round: approved=$approved refused=$refused used_count=$used" \
       "redemptions=$rows overlapped=$overlapped"

  if [ "$approved" != "1" ]; then
    echo "ROUND $round: $approved of 2 sessions were approved, exactly one must be"
    fail=1
  fi
  if [ "$refused" != "1" ]; then
    echo "ROUND $round: $refused of 2 sessions were refused with role:code_unusable," \
         "exactly one must be"
    fail=1
  fi
  if [ "$used" != "1" ] || [ "$rows" != "1" ]; then
    echo "ROUND $round: used_count=$used redemptions=$rows, both must be 1"
    fail=1
  fi
  if [ "$overlapped" != "yes" ]; then
    echo "ROUND $round: the two sessions did not overlap, so this round tested" \
         "nothing about the lock"
    fail=1
  fi
done

if [ "$fail" != "0" ]; then
  echo "FAILED: a single-use code was not single under concurrency"
  exit 1
fi
echo "ok: $ROUNDS rounds, each with exactly one approval, one role:code_unusable" \
     "refusal, used_count 1, one redemption row, and two overlapping sessions"
