#!/usr/bin/env bash
# Proves the 350-line cap still sees every hand-written file, on a tree small
# enough to read and with no network.
#
# The cap spent weeks excluding every path ending in "g<anything>dart": the glob
# `*.g.dart` reached the exclude regex with its dots unescaped, so `*_wiring.dart`,
# `*_tracking.dart`, `*_pricing.dart` and the rest of a family of twenty-eight
# hand-written files were never measured (found 26 Dec 2026, fixed in
# 97dceaf3). Nothing tested the gate itself, which is why the gate could be the
# broken thing for weeks; this is that test.
#
# Both directions are checked, because a fix that goes too far is the same bug
# mirrored:
#   1. a hand-written file whose path ends in g.dart is measured, and reported
#      when it is over the cap. The real one was
#      packages/orders/lib/src/domain/order_tracking.dart; the fixture uses a
#      name no exception line will ever carry, so an entry in OVERSIZE_ALLOWED
#      cannot make this case pass by accident;
#   2. a generated `*.g.dart` is still excluded, however long it is.
# Each tree differs from its control by one file, so a red is the file under
# test and not the harness.
#
# Usage: tools/test_check_file_size.sh
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# A tree shaped like this repo, carrying the real gate and the real
# tools/generated_paths.txt: what runs here is the pipeline CI runs, not a copy
# of its logic that could stay right while the script goes wrong.
make_tree() {
  local dir="$1"
  mkdir -p "$dir/tools" "$dir/packages/orders/lib/src/domain" \
           "$dir/packages/orders/lib/src/data"
  cp "$SCRIPT_DIR/check_file_size.sh" "$SCRIPT_DIR/generated_paths.txt" "$dir/tools/"
  fill "$dir/packages/orders/lib/src/domain/small.dart" 10
  ( cd "$dir" && git init -q && git config user.email test@example.com \
      && git config user.name test && git add -A && git commit -qm tree )
}

# $1 = path, $2 = number of lines
fill() {
  local f="$1" n="$2" i
  mkdir -p "$(dirname "$f")"
  : > "$f"
  for ((i = 1; i <= n; i++)); do echo "// line $i" >> "$f"; done
}

# $1 = tree; prints the gate's output, returns its exit status
run_gate() { ( cd "$1" && bash tools/check_file_size.sh ) 2>&1; }

# ---------------------------------------------------------------------------
# 1. A hand-written file whose path ends in g.dart is measured. This is the file
#    the unescaped pattern hid: `[^ ]*.g.dart` matched `order_tracking.dart`
#    because its `.` matched any character.
t1="$WORK/measured"
make_tree "$t1"
fill "$t1/packages/orders/lib/src/domain/order_wiring.dart" 400
( cd "$t1" && git add -A && git commit -qm big )
set +e; out=$(run_gate "$t1"); rc=$?; set -e
[ "$rc" -eq 1 ] || fail "a 400-line hand-written file ending in g.dart did not fail the gate (exit $rc)"
grep -q '^OVER 350 LINES (400): packages/orders/lib/src/domain/order_wiring.dart$' <<<"$out" \
  || fail "the over-cap hand-written file was not the one reported: $out"
grep -q 'small.dart' <<<"$out" && fail "a file under the cap was reported: $out"
grep -q 'Split these files before merging' <<<"$out" || fail "the failure did not carry the rule's line: $out"

# 2. Control: the same tree without that file passes, so the red above is the
#    file and not the tree.
t2="$WORK/control"
make_tree "$t2"
set +e; out=$(run_gate "$t2"); rc=$?; set -e
[ "$rc" -eq 0 ] || fail "the control tree failed the gate (exit $rc): $out"
grep -q '^file size check OK$' <<<"$out" || fail "the control tree did not pass: $out"

# 3. A generated *.g.dart stays excluded however long it is. A fix that escaped
#    too much (or dropped the exclusion) turns this red.
t3="$WORK/generated"
make_tree "$t3"
fill "$t3/packages/orders/lib/src/data/order.g.dart" 400
( cd "$t3" && git add -A && git commit -qm generated )
set +e; out=$(run_gate "$t3"); rc=$?; set -e
[ "$rc" -eq 0 ] || fail "a generated *.g.dart was measured against the cap (exit $rc): $out"
grep -q 'order.g.dart' <<<"$out" && fail "a generated file was reported: $out"

# 4. The tree as it is: the repo this test ships in passes its own gate.
set +e; out=$(cd "$SCRIPT_DIR/.." && bash tools/check_file_size.sh); rc=$?; set -e
[ "$rc" -eq 0 ] || fail "the repo itself does not pass the gate: $out"
grep -q '^file size check OK$' <<<"$out" || fail "the repo's own gate run did not pass: $out"

if [ "$FAILED" = 1 ]; then
  echo "the file size gate no longer sees what it must (see above)."
  exit 1
fi
echo "file size gate test OK: hand-written g.dart files are measured, generated ones are not"
