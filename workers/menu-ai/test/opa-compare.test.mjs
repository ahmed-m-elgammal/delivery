// The gate has to catch what it was written for. These are two readings of OPA
// page 1: the one the preview returned on 2026-12-05 (08:43Z, run 47500524372)
// and the same page after the worker empties a price it suspects. No model.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkKnown, compareToTruth } from './opa-compare.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const truth = JSON.parse(readFileSync(join(here, '../../../web/tests/fixtures/menus/opa-truth.json'), 'utf8')).pages;

const row = (name, price, tagged = false) => ({
  name: { ar: name },
  variants: [{ price: price === null ? null : price * 100, price_text: price === null ? null : String(price) }],
  needs_review: tagged || price === null,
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
  ['the preview reading of page 1 fails the gate on the untagged wrong prices', () => {
    const { failures } = compareToTruth(truth['1'], preview);
    const names = failures.map((entry) => entry.name).sort();
    assert.deepEqual(names, ['بول شيدر', 'وجبه اوبا', 'وجبه فاهيتا'].sort());
  }],
  ['a listed known-wrong price is reported, not failed', () => {
    const { failures, results } = compareToTruth(truth['1'], preview, [{ name: 'بول شيدر' }]);
    assert.ok(!failures.some((entry) => entry.name === 'بول شيدر'));
    assert.equal(results.find((entry) => entry.name === 'بول شيدر').verdict, 'KNOWN-WRONG');
  }],
  ['a known-wrong entry prints printed against read, every run', () => {
    const known = [{ name: 'بول شيدر', printed: 25, why: 'x' }];
    const { results } = compareToTruth(truth['1'], preview, known);
    const out = checkKnown(known, results);
    assert.equal(out.stale.length, 0);
    assert.match(out.lines.join('\n'), /بول شيدر printed 25, read 20/);
  }],
  ['a known-wrong entry the worker now reads right is stale, and the gate says so', () => {
    const known = [{ name: 'بول شيدر', printed: 25, why: 'x' }];
    const fixed = preview.map((entry) => (entry.name.ar === 'بوله شيدر' ? row('بوله شيدر', 25) : entry));
    const { results } = compareToTruth(truth['1'], fixed, known);
    const out = checkKnown(known, results);
    assert.equal(out.stale.length, 1);
    assert.match(out.lines.join('\n'), /STALE/);
  }],
  ['an entry whose row was not paired this run is neither stale nor checked', () => {
    const known = [{ name: 'بول شيدر', printed: 25, why: 'x' }];
    const gone = preview.filter((entry) => entry.name.ar !== 'بوله شيدر');
    const { results } = compareToTruth(truth['1'], gone, known);
    assert.equal(checkKnown(known, results).stale.length, 0);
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
