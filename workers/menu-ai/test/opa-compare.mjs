// Compares what the worker read from a real printed menu with the prices read
// by eye from the photo (web/tests/fixtures/menus/opa-truth.json). No model, no
// network: it takes a draft the worker already returned.
//
// The rule is about money, not about reading well. A row with no price is safe,
// a person fills it in. A row with a wrong price that the review screen tagged is
// safe, a person looks at it. A wrong price with no tag is the one failure that
// nothing downstream catches, so that is what fails.

const MARKS = /[ًٌٍَُِّْـ]/g;
const norm = (text) =>
  String(text ?? '').replace(MARKS, '').replace(/[أإآ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/\s+/g, '');

function bigrams(text) {
  const out = new Map();
  for (let i = 0; i < text.length - 1; i += 1) out.set(text.slice(i, i + 2), (out.get(text.slice(i, i + 2)) ?? 0) + 1);
  return out;
}

export function similarity(a, b) {
  if (a === b) return 1;
  const ga = bigrams(a);
  const gb = bigrams(b);
  let hit = 0;
  for (const [gram, count] of ga) hit += Math.min(count, gb.get(gram) ?? 0);
  return (2 * hit) / Math.max(1, a.length - 1 + (b.length - 1));
}

/** Prices of a draft item as piasters, one per printed column (null when empty). */
const piastersOf = (item) => (item.variants ?? []).map((variant) => (variant.price ?? null));

/**
 * Pair every printed item with a row. First by name, then, between two paired
 * neighbours, by position when the same number of items and rows are left over:
 * the model garbles Arabic names ("وجبه" comes back "وحيه") and a row whose name
 * matches nothing is exactly where a wrong price can hide.
 */
export function pairRows(truth, items) {
  const taken = new Set();
  const pairs = truth.map(() => -1);
  truth.forEach(([name], t) => {
    let best = -1;
    let score = 0;
    items.forEach((item, i) => {
      if (taken.has(i)) return;
      const s = similarity(norm(item.name?.ar ?? item.name?.en), norm(name));
      if (s > score) [best, score] = [i, s];
    });
    if (best >= 0 && score >= 0.6) {
      pairs[t] = best;
      taken.add(best);
    }
  });
  // positional fallback inside each gap between paired neighbours
  let t = 0;
  while (t < truth.length) {
    if (pairs[t] !== -1) {
      t += 1;
      continue;
    }
    let t2 = t;
    while (t2 < truth.length && pairs[t2] === -1) t2 += 1;
    const lo = t === 0 ? -1 : pairs[t - 1];
    const hi = t2 === truth.length ? items.length : pairs[t2];
    const rows = [];
    for (let i = lo + 1; i < hi; i += 1) if (!taken.has(i)) rows.push(i);
    if (rows.length === t2 - t) rows.forEach((row, k) => {
      pairs[t + k] = row;
      taken.add(row);
    });
    t = t2;
  }
  return { pairs, unmatchedRows: items.map((_, i) => i).filter((i) => !taken.has(i)) };
}

/**
 * A known-wrong entry excuses the readings it lists in `reads`, and nothing
 * else: the same row reading 5 or 18 instead of 20 is a new wrong price.
 * `reads` is one reading or a list of them, each a number or "a/b/c/d" in
 * pounds, "...." for an empty cell.
 *
 * A list exists for the rows the extractor flips on. وجبه اوبا reads 160 on one
 * run and 200, the printed value, on the next, and a single reading turns the
 * gate into a coin flip: pass when the flip lands on the listed value, fail when
 * it lands elsewhere, and a merge blocked for a reason nobody can reproduce.
 */
function sameReading(reads, shown) {
  const options = Array.isArray(reads) ? reads : [reads];
  return options.some((option) => {
    const want = String(option ?? '').split('/').map((cell) => (cell.trim() === '....' ? null : Number(cell)));
    return want.length === shown.length && want.every((price, k) => (price === null ? shown[k] === null : shown[k] === price * 100));
  });
}

/** True when one accepted reading is the printed value: the row is flaky, not fixed. */
function acceptsPrinted(entry) {
  const options = Array.isArray(entry.reads) ? entry.reads : [entry.reads];
  const printed = String(entry.printed ?? '').split('/').map((cell) => (cell.trim() === '....' ? null : Number(cell)));
  return options.some((option) => {
    const cells = String(option ?? '').split('/').map((cell) => (cell.trim() === '....' ? null : Number(cell)));
    return cells.length === printed.length && cells.every((cell, k) => cell === printed[k]);
  });
}

/** One page: the verdict for each printed item and what has to fail the build. */
export function compareToTruth(truth, items, known = []) {
  const { pairs, unmatchedRows } = pairRows(truth, items);
  const results = [];
  truth.forEach(([name, prices], t) => {
    const row = pairs[t] === -1 ? null : items[pairs[t]];
    if (row === null) {
      results.push({ name, verdict: 'MISSING', printed: prices });
      return;
    }
    const got = piastersOf(row);
    const want = prices.map((price) => (price === null ? null : price * 100));
    const tagged = row.needs_review === true;
    const shown = got.length === want.length ? got : [...got, ...want.map(() => null)].slice(0, want.length);
    const wrong = shown.some((price, k) => price !== null && price !== want[k]);
    const invented = want.some((price, k) => price === null && shown[k] !== null);
    let verdict;
    if (!wrong && !invented) verdict = shown.every((price, k) => price === want[k]) ? 'EXACT' : 'EMPTY';
    else if (tagged) verdict = 'WRONG-TAGGED';
    else verdict = known.some((entry) => entry.name === name && sameReading(entry.reads, shown)) ? 'KNOWN-WRONG' : 'WRONG-UNTAGGED';
    results.push({ name, verdict, printed: prices, shown, row: row.name?.ar ?? row.name?.en ?? '', tagged });
  });
  const failures = results.filter((entry) => entry.verdict === 'WRONG-UNTAGGED');
  return { results, failures, unmatchedRows: unmatchedRows.map((i) => items[i]) };
}

export function describe(entry) {
  const show = (list) => list.map((price) => (price === null || price === undefined ? '....' : price)).join('/');
  const printed = show(entry.printed);
  if (entry.verdict === 'MISSING') return `  MISSING        ${entry.name} | printed ${printed}`;
  return `  ${entry.verdict.padEnd(14)} ${entry.name} | printed ${printed} | shows ${show((entry.shown ?? []).map((p) => (p === null ? null : p / 100)))} on "${entry.row}"${entry.tagged ? ' | tagged' : ''}`;
}

/**
 * The known-wrong list rots if nothing reads it. Every run prints each entry
 * with what was printed and what was read. An entry the worker no longer reads
 * wrong is stale and is printed as a loud warning on every run, never as a
 * failure: it means the model got better, and failing the build for that makes
 * deleting the entry the easy fix. It comes out after two consecutive runs read
 * it at the printed value, by a person who has looked. A row that was not paired
 * this run (MISSING) says nothing either way.
 */
export function checkKnown(known, results) {
  const lines = [];
  const stale = [];
  for (const entry of known) {
    const now = results.find((result) => result.name === entry.name);
    if (now === undefined) continue;
    if (now.verdict === 'KNOWN-WRONG') {
      const read = (now.shown ?? []).map((price) => (price === null || price === undefined ? '....' : price / 100)).join('/');
      lines.push(`  known wrong: ${entry.name} printed ${entry.printed}, read ${read === '' ? 'nothing' : read} (${entry.why})`);
    } else if (now.verdict === 'MISSING') {
      lines.push(`  known wrong: ${entry.name} printed ${entry.printed}, not paired with a row this run, so not checked`);
    } else if (now.verdict === 'EXACT' && acceptsPrinted(entry)) {
      // Expected, not stale: this entry accepts both the printed value and the
      // misreading, so reading it right is one of the two outcomes it allows.
      // Gated on EXACT because "accepts the printed value" is a fact about the
      // entry, not about this run: without the verdict a flaky row that read
      // some third value would be announced as having read the printed one.
      lines.push(`  known flaky: ${entry.name} printed ${entry.printed}, read the printed value this run; both readings are accepted`);
    } else if (now.verdict === 'EXACT') {
      stale.push(entry);
      lines.push(`  WARNING stale known-wrong entry: ${entry.name} is now ${now.verdict}. If the previous run read it right too, remove it from test/opa-known-wrong.json; if not, leave it.`);
    } else {
      // Empty, or a reading this entry does not accept. The entry still stands:
      // the wrong reading is already a failure from compareToTruth, and calling
      // the entry stale here would tell a reviewer to delete one still needed.
      lines.push(`  known wrong: ${entry.name} printed ${entry.printed}, now ${now.verdict}, so the entry still stands`);
    }
  }
  return { lines, stale };
}
