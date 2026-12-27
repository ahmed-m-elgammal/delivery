#!/usr/bin/env bash
# Three sheet frames, three states - not one state drawn three times.
#
# The sheet refuses a chosen time that is not after the clock it reads. On 26 Dec
# the preview pinned the clock it drew with (18:07) while the schedule judged by
# the wall clock, and every slot in the list was on that same day. By the morning
# of the 27th every tap was refused, so one tap and four hundred taps both drew
# the sheet exactly as it opens: cart_slot_step_* and cart_slot_max_* became
# byte-identical copies of cart_slot_sheet_*, the goldens run committed them, and
# the run reported success. A green run and a picture that cannot be told apart
# from the one before it is the failure this catches.
#
# It proves the frames are three different pictures. It does not prove the
# difference is the right one - that is still the eyes of whoever reviews them.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIR="$ROOT/packages/cart/test/goldens"
FAILED=0

for lang in en ar; do
  sheet="$DIR/cart_slot_sheet_$lang.png"
  step="$DIR/cart_slot_step_$lang.png"
  max="$DIR/cart_slot_max_$lang.png"
  missing=0
  for f in "$sheet" "$step" "$max"; do
    if [ ! -f "$f" ]; then
      echo "missing frame: packages/cart/test/goldens/$(basename "$f")" >&2
      missing=1
      FAILED=1
    fi
  done
  [ "$missing" -eq 0 ] || continue

  pair() {
    if cmp -s "$1" "$2"; then
      echo "FAIL ($lang): $(basename "$1") and $(basename "$2") are the same picture" >&2
      echo "             the sheet as it opens, one step in and the last step must be three states" >&2
      FAILED=1
    fi
  }
  pair "$sheet" "$step"
  pair "$step" "$max"
  pair "$sheet" "$max"
done

if [ "$FAILED" -ne 0 ]; then
  echo "the sheet frames cannot be told apart; a tap is not moving the wheel" >&2
  exit 1
fi

echo "sheet frames differ: the sheet, one step and the last step are three pictures in both languages"
