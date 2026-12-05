// What these prove: the comparison fails on a wrong price nothing tagged, and
// passes the safe cases. `preview` below is the draft the preview returned for
// OPA page 1 on 2026-12-05 (08:43Z, run 47500524372), BEFORE rows.ts tagged
// anything. The worker now tags two of its three wrong prices before the gate
// sees them, so this is a test of the comparison on a hand-built untagged
// reading, not a replay of what the gate sees today. No model.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';
import { checkKnown, compareToTruth } from './opa-compare.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const truth = JSON.parse(readFileSync(join(here, '../../../web/tests/fixtures/menus/opa-truth.json'), 'utf8')).pages;

const row = (name, price, tagged = false) => ({
  name: { ar: name },
  variants: [{ price: price === null ? null : price * 100, price_text: price === null ? null : String(price) }],
  needs_review: tagged || price === null,
});

const sized = (name, prices) => ({
  name: { ar: name },
  variants: prices.map((price) => ({ price: price === null ? null : price * 100, price_text: price === null ? null : String(price) })),
  needs_review: false,
});

// what the preview returned: names as the model garbled them, prices as read
const preview = [
  row('شير بوكس', 400), row('بوكس اوبا', 580), row('بوكس الاما', 750),
  row('كيده اسكندراني', 60), row('سجق', 60), row('ميكشكو', 95),
  row('وحيه زنجر', 160), row('وحيه لاهمو', 160), row('وحيه اوبا', 160), row('وحيه بانيه', 160), row('وحيه فاهيتا', 170), row('مكرونه فوتوتشيني', null),
  row('وحيه كيدز ميل لحم', 100), row('وحيه كيدز ميل شكن', null),
  row('بطاطس ملح', 35), row('بطاطس شيدر', 50), row('بطاطس شيدر هالبينو', 60), row('بطاطس شيدر استريستش', 90),
  row('موزريلا ستيك', 25), row('بوله شيدر', 20), row('بوله هالبينو', 20), row('بوله خيار مخلل', 20),
];

const cases = [
  ['the pre-tagging preview draft of page 1 has three untagged wrong prices and the comparison names all three', () => {
    const { failures } = compareToTruth(truth['1'], preview);
    const names = failures.map((entry) => entry.name).sort();
    assert.deepEqual(names, ['بول شيدر', 'وجبه اوبا', 'وجبه فاهيتا'].sort());
  }],
  ['a listed known-wrong price is reported, not failed', () => {
    const { failures, results } = compareToTruth(truth['1'], preview, [{ name: 'بول شيدر', reads: 20 }]);
    assert.ok(!failures.some((entry) => entry.name === 'بول شيدر'));
    assert.equal(results.find((entry) => entry.name === 'بول شيدر').verdict, 'KNOWN-WRONG');
  }],
  ['a known-wrong entry prints printed against read, every run', () => {
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'x' }];
    const { results } = compareToTruth(truth['1'], preview, known);
    const out = checkKnown(known, results);
    assert.equal(out.stale.length, 0);
    assert.match(out.lines.join('\n'), /بول شيدر printed 25, read 20/);
  }],
  ['a known-wrong entry the worker now reads right is stale, and the gate says so', () => {
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'x' }];
    const fixed = preview.map((entry) => (entry.name.ar === 'بوله شيدر' ? row('بوله شيدر', 25) : entry));
    const { results } = compareToTruth(truth['1'], fixed, known);
    const out = checkKnown(known, results);
    assert.equal(out.stale.length, 1);
    assert.match(out.lines.join('\n'), /WARNING stale known-wrong/);
  }],
  ['an entry whose row was not paired this run is neither stale nor checked', () => {
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'x' }];
    const gone = preview.filter((entry) => entry.name.ar !== 'بوله شيدر');
    const { results } = compareToTruth(truth['1'], gone, known);
    assert.equal(checkKnown(known, results).stale.length, 0);
  }],
  ['a known-wrong entry excuses only the value it lists: the same row at another wrong value fails', () => {
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'x' }];
    for (const price of [5, 18]) {
      const reading = preview.map((entry) => (entry.name.ar === 'بوله شيدر' ? row('بوله شيدر', price) : entry));
      const { failures } = compareToTruth(truth['1'], reading, known);
      assert.ok(failures.some((entry) => entry.name === 'بول شيدر'), `reading ${price} must fail`);
    }
  }],
  ['page 2: an exact read of every size passes', () => {
    const page = truth['2'];
    const reading = page.map(([name, prices]) => sized(name, prices));
    const { failures, results } = compareToTruth(page, reading);
    assert.equal(failures.length, 0);
    assert.ok(results.every((entry) => entry.verdict === 'EXACT'));
  }],
  ['page 2: كلاسيك reading 250 for the printed 270 fails', () => {
    const page = truth['2'];
    const reading = page.map(([name, prices]) => (name === 'كلاسيك' ? sized(name, [250, 210, 150, 120]) : sized(name, prices)));
    const { failures } = compareToTruth(page, reading);
    assert.deepEqual(failures.map((entry) => entry.name), ['كلاسيك']);
  }],
  ['page 2: a price invented in a printed blank column fails', () => {
    const page = truth['2'];
    const reading = page.map(([name, prices]) => (name === 'انجري اوبا' ? sized(name, [180, null, 200, 160]) : sized(name, prices)));
    const { failures } = compareToTruth(page, reading);
    assert.deepEqual(failures.map((entry) => entry.name), ['انجري اوبا']);
  }],
  ['page 2: the اوبش misread (170/140 read as 160/130) fails unless it is listed with that exact reading', () => {
    const page = truth['2'];
    const reading = page.map(([name, prices]) => (name === 'اوبش' ? sized(name, [280, 230, 160, 130]) : sized(name, prices)));
    assert.deepEqual(compareToTruth(page, reading).failures.map((entry) => entry.name), ['اوبش']);
    const known = [{ name: 'اوبش', reads: '280/230/160/130' }];
    assert.equal(compareToTruth(page, reading, known).failures.length, 0);
    const other = page.map(([name, prices]) => (name === 'اوبش' ? sized(name, [280, 230, 150, 130]) : sized(name, prices)));
    assert.deepEqual(compareToTruth(page, other, known).failures.map((entry) => entry.name), ['اوبش']);
  }],
  ['under --strict a worker that never answers fails the build and says it did not run', () => {
    const run = spawnSync(
      process.execPath,
      [join(here, 'photo-report.mjs'), '--url', 'http://127.0.0.1:1', '--image', join(here, 'fixtures/real/opa-page1.jpg'), '--truth', join(here, '../../../web/tests/fixtures/menus/opa-truth.json'), '--strict'],
      { encoding: 'utf8' },
    );
    assert.equal(run.status, 1);
    assert.match(run.stdout, /PRICE_GATE result=not-run strict=yes pages_compared=0\/1/);
    assert.doesNotMatch(run.stdout, /strictness decided|the price gate above decides/);
  }],
  ['without --strict the same dead worker reports not-run and does not fail', () => {
    const run = spawnSync(
      process.execPath,
      [join(here, 'photo-report.mjs'), '--url', 'http://127.0.0.1:1', '--image', join(here, 'fixtures/real/opa-page1.jpg'), '--truth', join(here, '../../../web/tests/fixtures/menus/opa-truth.json')],
      { encoding: 'utf8' },
    );
    assert.equal(run.status, 0);
    assert.match(run.stdout, /PRICE_GATE result=not-run strict=no/);
  }],
  ['an empty price is not a failure', () => {
    const { failures, results } = compareToTruth(truth['1'], preview);
    assert.ok(!failures.some((entry) => entry.name === 'مكرونه فوتوتشيني'));
    assert.equal(results.find((entry) => entry.name === 'مكرونه فوتوتشيني').verdict, 'EMPTY');
  }],
  ['a wrong price the review screen tagged is not a failure', () => {
    const reading = preview.map((entry) => (entry.name.ar === 'وحيه فاهيتا' || entry.name.ar === 'وحيه اوبا' || entry.name.ar === 'بوله شيدر' ? { ...entry, needs_review: true } : entry));
    const { failures, results } = compareToTruth(truth['1'], reading);
    assert.equal(failures.length, 0);
    assert.equal(results.find((entry) => entry.name === 'وجبه فاهيتا').verdict, 'WRONG-TAGGED');
  }],
  ['a flaky entry passes whichever way the flip landed', () => {
    const known = [{ name: 'وجبه اوبا', printed: 200, reads: [160, 200] }];
    const wrong = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? row('وحيه اوبا', 160) : entry));
    const right = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? row('وحيه اوبا', 200) : entry));
    const names = (reading) => compareToTruth(truth['1'], reading, known).failures.map((entry) => entry.name);
    assert.ok(!names(wrong).includes('وجبه اوبا'));
    assert.ok(!names(right).includes('وجبه اوبا'));
    const elsewhere = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? row('وحيه اوبا', 170) : entry));
    assert.ok(names(elsewhere).includes('وجبه اوبا'));
  }],
  ['a flaky entry reading the printed value is reported, not called stale', () => {
    const known = [{ name: 'وجبه اوبا', printed: 200, reads: [160, 200], why: 'flips' }];
    const right = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? row('وحيه اوبا', 200) : entry));
    const { results } = compareToTruth(truth['1'], right, known);
    const { lines, stale } = checkKnown(known, results);
    assert.equal(stale.length, 0);
    assert.match(lines.join('\n'), /known flaky: وجبه اوبا printed 200, read the printed value this run/);
  }],
  ['a flaky entry reading a third value is a failure, and is neither flaky nor stale', () => {
    const known = [{ name: 'وجبه اوبا', printed: 200, reads: [160, 200], why: 'flips' }];
    const third = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? row('وحيه اوبا', 170) : entry));
    const { failures, results } = compareToTruth(truth['1'], third, known);
    assert.ok(failures.some((entry) => entry.name === 'وجبه اوبا'));
    const { lines, stale } = checkKnown(known, results);
    const said = lines.join('\n');
    assert.equal(stale.length, 0);
    assert.doesNotMatch(said, /known flaky/);
    assert.match(said, /now WRONG-UNTAGGED, so the entry still stands/);
  }],
  ['an entry with one reading is still stale when the row reads right', () => {
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'one reading' }];
    const right = preview.map((entry) => (entry.name.ar === 'بوله شيدر' ? row('بوله شيدر', 25) : entry));
    const { results } = compareToTruth(truth['1'], right, known);
    assert.equal(checkKnown(known, results).stale.length, 1);
  }],
  ['a name the model garbled is still paired by position, so its price is checked', () => {
    const reading = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? { ...entry, name: { ar: 'xx' } } : entry));
    const { failures } = compareToTruth(truth['1'], reading);
    assert.ok(failures.some((entry) => entry.name === 'وجبه اوبا'));
  }],
];

let failed = 0;
for (const [name, check] of cases) {
  try {
    check();
    console.log(`ok   ${name}`);
  } catch (error) {
    failed += 1;
    console.error(`FAIL ${name}\n${error instanceof Error ? error.message : error}`);
  }
}
if (failed > 0) process.exit(1);
console.log(`${cases.length} gate cases passed`);
