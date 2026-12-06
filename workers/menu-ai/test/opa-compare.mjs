// Compares what the worker read from a real printed menu with the prices read
// by eye from the photo (web/tests/fixtures/menus/opa-truth.json). No model, no
// network: it takes a draft the worker already returned.
//
// The rule is about money, not about reading well. A row with no price is safe,
// a person fills it in. A row with a wrong price that the review screen tagged is
// safe, a person looks at it. A wrong price with no tag is the one failure that
// nothing downstream catches, so that is what fails.
//
// One page is read twice, and the two reads are compared with each other before
// anything is called a defect. The same photo, the same code and temperature 0
// still came back with a different row count and a different price on one run in
// three (test/MEASUREMENT-NOTES.md), so a single wrong read says the sample moved,
// not the reader. A row both reads got wrong is the reader. A row they disagree
// on is the drift, and it is reported rather than failed: failing it would make
// the build's colour depend on which way the coin landed.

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

/** A list of prices for a person to read: "...." for a blank cell. */
const showPrices = (list) => list.map((price) => (price === null || price === undefined ? '....' : price)).join('/');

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
 * A known-wrong entry excuses one reading, the value it lists in `reads`, and
 * nothing else: the same row reading 5 or 18 instead of 20 is a new wrong price.
 * `reads` is a number or "a/b/c/d" in pounds, "...." for an empty cell.
 */
function sameReading(reads, shown) {
  const want = String(reads ?? '').split('/').map((cell) => (cell.trim() === '....' ? null : Number(cell)));
  return want.length === shown.length && want.every((price, k) => (price === null ? shown[k] === null : shown[k] === price * 100));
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
  const printed = showPrices(entry.printed);
  if (entry.verdict === 'MISSING') return `  MISSING        ${entry.name} | printed ${printed}`;
  return `  ${entry.verdict.padEnd(14)} ${entry.name} | printed ${printed} | shows ${showPrices((entry.shown ?? []).map((p) => (p === null ? null : p / 100)))} on "${entry.row}"${entry.tagged ? ' | tagged' : ''}`;
}

/** The prices a read showed, in pounds, or the fact that it did not pair the row. */
const readingOf = (entry) =>
  entry.verdict === 'MISSING' ? 'no row' : `${showPrices((entry.shown ?? []).map((p) => (p === null ? null : p / 100)))}${entry.tagged ? ' (tagged)' : ''}`;

/**
 * One page read twice, row by row. The states are the whole point of the second
 * read:
 *
 *   agreed-right  both reads showed the printed price (or a blank, or a price
 *                 the review screen tagged): nothing to do.
 *   agreed-wrong  both reads showed the same wrong price: the reader is wrong,
 *                 and the sample was not the reason.
 *   disagreed     the two reads showed different prices, or one paired the row
 *                 and the other did not: this is the drift, and it is what the
 *                 second read exists to measure.
 *   unread        neither read paired the row, so neither says anything about it.
 *
 * A row is agreed only when the two reads showed the same prices. A price both
 * reads showed and one of them tagged is still agreed-wrong: the price is wrong
 * twice, and only one of the two reads told a person to look.
 */
export function compareTwoReads(first, second) {
  if (first.length !== second.length) {
    throw new Error(`the two reads are of different pages: ${first.length} printed rows against ${second.length}`);
  }
  const rows = first.map((a, i) => {
    const b = second[i];
    if (a.name !== b.name) throw new Error(`the two reads are of different pages: "${a.name}" against "${b.name}"`);
    const missing = (entry) => entry.verdict === 'MISSING';
    const agreed = !missing(a) && !missing(b) && (a.shown ?? []).length === (b.shown ?? []).length
      && (a.shown ?? []).every((price, k) => price === (b.shown ?? [])[k]);
    let state;
    if (missing(a) && missing(b)) state = 'unread';
    else if (!agreed) state = 'disagreed';
    else if (a.verdict === 'WRONG-UNTAGGED' || b.verdict === 'WRONG-UNTAGGED') state = 'agreed-wrong';
    else state = 'agreed-right';
    return { name: a.name, printed: a.printed, first: a, second: b, state };
  });
  const count = (state) => rows.filter((row) => row.state === state).length;
  return { rows, agreedRight: count('agreed-right'), agreedWrong: count('agreed-wrong'), disagreed: count('disagreed'), unread: count('unread') };
}

/** One row of the side-by-side table: what each read showed, and what that makes it. */
export function describeTwoReads(row) {
  return `  ${row.state.padEnd(14)} ${row.name} | printed ${showPrices(row.printed)} | read 1 ${readingOf(row.first)} | read 2 ${readingOf(row.second)}`;
}

/** A row both reads got wrong, said so that the red names the row and both reads. */
export function describeAgreedWrong(row) {
  return `${row.name} | printed ${showPrices(row.printed)} | both reads wrong: read 1 showed ${readingOf(row.first)}, read 2 showed ${readingOf(row.second)}`;
}

/**
 * The known-wrong list rots if nothing reads it, and a warning is not a reader.
 * Every run prints each entry with what was printed and what was read. An entry
 * the worker no longer reads wrong is stale, and a stale entry fails the gate:
 * the list is a claim that this row reads wrong, the run says it does not, and a
 * claim nothing checks is the same shape as a test that cannot fail. It comes out
 * after two consecutive runs read it at the printed value, by a person who has
 * looked at what changed. A row that was not paired in a read (MISSING) says
 * nothing either way, and with two reads a single wrong read keeps the entry:
 * the row still reads wrong some of the time, which is what the entry claims.
 */
export function checkKnown(known, ...reads) {
  const lines = [];
  const stale = [];
  for (const entry of known) {
    const seen = reads.map((results) => results.find((result) => result.name === entry.name));
    if (seen.some((result) => result === undefined || result.verdict === 'MISSING')) {
      lines.push(`  known wrong: ${entry.name} printed ${entry.printed}, not paired with a row in every read this run, so not checked`);
      continue;
    }
    const wrong = seen.find((result) => result.verdict === 'KNOWN-WRONG');
    if (wrong !== undefined) {
      const read = showPrices((wrong.shown ?? []).map((price) => (price === null ? null : price / 100)));
      lines.push(`  known wrong: ${entry.name} printed ${entry.printed}, read ${read === '' ? 'nothing' : read} (${entry.why})`);
    } else {
      stale.push(entry);
      const verdicts = seen.map((result) => result.verdict).join(' and ');
      lines.push(`  STALE          ${entry.name} is now ${verdicts}, and the list still says it reads wrong: remove it from test/opa-known-wrong.json.`);
    }
  }
  return { lines, stale };
}

/**
 * What the gate decides, from what it saw. A row both reads got wrong fails the
 * build: the reader is wrong, and no retry would tell us anything new. A row the
 * two reads disagreed on does not fail it, and the count is printed on the gate's
 * own line, because that number is the measurement and a red that depends on
 * which way a coin landed is not a check. A stale known-wrong entry fails it too.
 * A page that was not read twice is neither a pass nor a failure of the reading:
 * it is a gate that did not run, and it says so.
 */
export function gateOutcome({ agreedWrong, disagreed = 0, stale, gateRan, pagesWanted }) {
  const ranAll = gateRan === pagesWanted;
  const result = agreedWrong > 0 || stale > 0 ? 'fail' : ranAll ? 'pass' : gateRan === 0 ? 'not-run' : 'incomplete';
  const detail = [
    agreedWrong > 0 ? `${agreedWrong} row(s) wrong in both reads: the reader is wrong, not the sample` : '',
    disagreed > 0 ? `${disagreed} row(s) the two reads disagreed on (reported, not failed)` : '',
    stale > 0 ? `${stale} stale known-wrong entr${stale === 1 ? 'y' : 'ies'}: the row now reads right in both reads, so the list is out of date` : '',
    !ranAll ? `read twice and compared ${gateRan} of ${pagesWanted} page(s), the rest were not (refused, unreachable or unreadable, see above)` : '',
  ].filter(Boolean);
  return { result, ranAll, detail };
}
