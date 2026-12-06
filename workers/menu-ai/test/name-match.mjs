// Matching a returned menu row to the row printed on the menu, by name.
//
// Exact name first, then the hand-written allowance in name-allowance.mjs, then
// the pre-existing prefix/two-edit fallback. Whitespace removal and that fuzzy
// fallback predate the allowance; they are not new allowance rules. One row can be claimed by one
// returned row only, so a row can never be counted twice.

import { NAME_ALLOWANCE } from './name-allowance.mjs';

const squash = (name) => String(name ?? '').replace(/\s+/g, '');

/** True when the two names differ by at most two inserted, dropped or swapped letters. */
export function oneEditApart(a, b) {
  if (a === b) return true;
  const long = a.length >= b.length ? a : b;
  const short = a.length >= b.length ? b : a;
  let i = 0;
  let j = 0;
  let edits = 0;
  while (i < long.length && j < short.length) {
    if (long[i] === short[j]) {
      i += 1;
      j += 1;
      continue;
    }
    edits += 1;
    if (edits > 2) return false;
    i += 1;
    if (long.length === short.length) j += 1;
  }
  return edits + (long.length - i) <= 2;
}

/** An allowance pair that names exactly this printed row and this reading. */
function allowedSameRow(printedName, readName, allowance) {
  return allowance.some((pair) => pair.printed === printedName && pair.read === readName);
}

/**
 * Pair each returned entry with the printed row it came from.
 * printed: [{ name, piasters, ... }] from the menu the image was rendered from.
 */
export function matchRows(entries, printed, allowance = NAME_ALLOWANCE) {
  const used = new Set();
  const pairs = [];
  for (const entry of entries) {
    const name = squash(entry.name);
    if (name === '') continue;
    const exact = printed.findIndex((row, index) => !used.has(index) && squash(row.name) === name);
    const allowed = exact >= 0 ? -1 : printed.findIndex((row, index) => !used.has(index) && allowedSameRow(row.name, String(entry.name ?? ''), allowance));
    const near = exact >= 0 ? exact : allowed >= 0 ? allowed : printed.findIndex((row, index) => {
      if (used.has(index)) return false;
      const rowName = squash(row.name);
      if (rowName.startsWith(name) || name.startsWith(rowName)) return true;
      // a small vision model drops or swaps a letter: كريسبي read as كريسي is
      // the same printed row, and calling it a different row would hide it
      return Math.abs(rowName.length - name.length) <= 2 && oneEditApart(rowName, name);
    });
    if (near < 0) { pairs.push({ entry, row: null }); continue; }
    used.add(near);
    pairs.push({ entry, row: printed[near] });
  }
  const rightPrice = pairs.filter((pair) => pair.row !== null && pair.row.piasters !== null && pair.entry.price === pair.row.piasters);
  const wrongPrice = pairs.filter((pair) => pair.row !== null && pair.row.piasters !== null && pair.entry.price !== null && pair.entry.price !== pair.row.piasters);
  return { pairs, rightPrice, wrongPrice };
}
