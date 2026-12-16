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
  # only thing they contend on. Which one wins is not asserted - the loop always
  # launches A first, so A is usually the winner, and a red run is easier to
  # read knowing that.
  for who in "$A" "$B"; do
    (
      psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "
        select set_config('request.jwt.claims', '{\"sub\":\"$who\"}', false);
        select redeem_role_code('$code');" >"$W/$who.out" 2>&1
      echo "$?" >"$W/$who.status"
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

  used=$(q "select used_count from role_codes where note = '$note'")
  rows=$(q "select count(*) from role_code_redemptions r
              join role_codes c on c.id = r.code_id where c.note = '$note'")

  # printed every round, so a green log shows the figures instead of implying them
  echo "ROUND $round: approved=$approved refused=$refused used_count=$used" \
       "redemptions=$rows"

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
done

# The held-lock round ---------------------------------------------------------
#
# The concurrent round above proves exclusivity but not the wait: the winner's
# statement is fast, so the loser would be refused with or without FOR UPDATE
# (without the lock it would be approved, which that round does catch). What it
# cannot show is that the loser was made to WAIT for the winner, and that is the
# property the code depends on.
#
# So one session holds the row lock on purpose - the redeem inside an open
# transaction, then a sleep before the commit - and the other calls the same
# code 100ms in. If the lock is there the second call cannot return until the
# first commits, so it answers role:code_unusable only after waiting. If the
# lock is missing it answers in connection time. The elapsed time is the proof.
LOCK_HOLD_MS=400
LOCK_AFTER_MS=100
LOCK_MIN_WAIT_MS=200
now_ms() { python3 -c 'import time; print(int(time.time() * 1000))'; }

must "delete from user_roles where user_id in ('$A','$B') and role = 'rider'"
must "delete from riders where user_id in ('$A','$B')"
lock_note="race-$BASE-lock"
lock_code=$(psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "
  select set_config('request.jwt.claims', '{\"sub\":\"$ADM\"}', false);
  select admin_create_role_code(1, now() + interval '1 hour', '$lock_note');" | tail -1)
if [ -z "$lock_code" ]; then
  echo "FIXTURE ERROR: the held-lock round made no code"; exit 1
fi

(
  psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "
    begin;
    select set_config('request.jwt.claims', '{\"sub\":\"$A\"}', false);
    select redeem_role_code('$lock_code');
    select pg_sleep($(python3 -c "print($LOCK_HOLD_MS / 1000)")); 
    commit;" >"$W/lock_a.out" 2>&1
  echo "$?" >"$W/lock_a.status"
) &
lock_a_pid=$!
sleep "$(python3 -c "print($LOCK_AFTER_MS / 1000)")"
b_started=$(now_ms)
psql "$DB" -v ON_ERROR_STOP=1 -At -q -c "
  select set_config('request.jwt.claims', '{\"sub\":\"$B\"}', false);
  select redeem_role_code('$lock_code');" >"$W/lock_b.out" 2>&1
b_status=$?
b_waited=$(( $(now_ms) - b_started ))
wait "$lock_a_pid"
a_status=$(cat "$W/lock_a.status" 2>/dev/null || echo 1)

lock_ok=1
if [ "$a_status" != "0" ]; then
  echo "LOCK: the holding session failed (status=$a_status), so the round proves nothing"
  printf '%s\n' "$(cat "$W/lock_a.out" 2>/dev/null)" | sed 's/^/    /'
  lock_ok=0
fi
if [ "$b_status" = "0" ]; then
  echo "LOCK: the second session was approved while the first held the row"
  lock_ok=0
elif ! grep -q 'role:code_unusable' "$W/lock_b.out"; then
  echo "LOCK: the second session was refused with something other than role:code_unusable"
  printf '%s\n' "$(cat "$W/lock_b.out" 2>/dev/null)" | sed 's/^/    /'
  lock_ok=0
fi
if [ "$b_waited" -lt "$LOCK_MIN_WAIT_MS" ]; then
  echo "LOCK: the second session answered in ${b_waited}ms while the first held the row" \
       "for ${LOCK_HOLD_MS}ms, so it did not wait on the row lock"
  lock_ok=0
fi
echo "LOCK: the first session held the row for ${LOCK_HOLD_MS}ms, the second answered" \
     "role:code_unusable after ${b_waited}ms"
if [ "$lock_ok" != "1" ]; then
  fail=1
fi

if [ "$fail" != "0" ]; then
  echo "FAILED: a single-use code was not single under concurrency"
  exit 1
fi
echo "ok: $ROUNDS rounds, each with exactly one approval, one role:code_unusable" \
     "refusal, used_count 1 and one redemption row, plus the held-lock round"
