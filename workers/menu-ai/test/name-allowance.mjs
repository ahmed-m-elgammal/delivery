// Rows the worker reads with different letters than the menu prints, kept as an
// explicit hand-written list so every one of them is a reviewable edit instead
// of a fuzzy rule that quietly folds other names together.
//
// What a pair may and may not do, and what holds it to that:
//   - it applies to the name match only. It cannot move a price, add a row, or
//     change the printed denominator or double-count a row: test/name-match.test.mjs runs the matcher and checks
//     the prices and the counts with the allowance in place.
//   - it names one printed row and one reading that was actually returned, with
//     the run it came from. A pair with no observed reading is not allowed.
//   - the list is pinned by the test, so adding a pair fails until someone
//     updates the pin in the same commit, on purpose.
//
// printed: the name in web/tests/fixtures/menus/plainmenu.csv, which is what the
//          fixture image was rendered from.
// read:    the name the worker returned for that row.
// seen:    where that reading was observed.

export const NAME_ALLOWANCE = [
  {
    printed: 'مياة صغيرة',
    read: 'ماء صغيرة',
    reason: 'the menu prints مياة, the worker returns the standard spelling ماء: one row, one price',
    seen: 'run 47624655251 (PR #445 strict proof on menu-ar.png) and run 47624167283 before it',
  },
  {
    printed: 'مياة كبيرة',
    read: 'ماء كبيرة',
    reason: 'same row as the small water: مياة printed, ماء returned',
    seen: 'run 47624655251 (PR #445 strict proof on menu-ar.png) and run 47624167283 before it',
  },
];
