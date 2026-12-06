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
import { spawn, spawnSync } from 'node:child_process';
import { createServer } from 'node:http';
import { checkKnown, compareToTruth, compareTwoReads, describeAgreedWrong, gateOutcome } from './opa-compare.mjs';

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
  ['a known-wrong entry the worker now reads right is stale, and the gate fails on it', () => {
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'x' }];
    const fixed = preview.map((entry) => (entry.name.ar === 'بوله شيدر' ? row('بوله شيدر', 25) : entry));
    const { results } = compareToTruth(truth['1'], fixed, known);
    const out = checkKnown(known, results);
    assert.equal(out.stale.length, 1);
    assert.match(out.lines.join('\n'), /STALE\s+بول شيدر is now EXACT/);
    const outcome = gateOutcome({ agreedWrong: 0, stale: out.stale.length, gateRan: 1, pagesWanted: 1 });
    assert.equal(outcome.result, 'fail', 'a stale entry must fail the gate, not warn');
    assert.match(outcome.detail.join('; '), /1 stale known-wrong entry/);
  }],
  ['no failures, no stale entries and every page read is a pass', () => {
    assert.equal(gateOutcome({ agreedWrong: 0, stale: 0, gateRan: 2, pagesWanted: 2 }).result, 'pass');
  }],
  ['a wrong untagged price and a stale entry both fail, and the line names both', () => {
    const outcome = gateOutcome({ agreedWrong: 1, stale: 1, gateRan: 2, pagesWanted: 2 });
    assert.equal(outcome.result, 'fail');
    assert.match(outcome.detail.join('; '), /1 row\(s\) wrong in both reads/);
    assert.match(outcome.detail.join('; '), /1 stale known-wrong entry/);
  }],
  ['a page that was not read is not a pass, stale or not', () => {
    assert.equal(gateOutcome({ agreedWrong: 0, stale: 0, gateRan: 1, pagesWanted: 2 }).result, 'incomplete');
    assert.equal(gateOutcome({ agreedWrong: 0, stale: 0, gateRan: 0, pagesWanted: 2 }).result, 'not-run');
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
  ['a row wrong in both reads is agreed-wrong, one wrong in a single read is disagreed, and neither is averaged', () => {
    const page = truth['1'];
    const right = page.map(([name, prices]) => sized(name, prices));
    const wrongFaheeta = right.map((entry) => (entry.name.ar === 'وجبه فاهيتا' ? sized('وجبه فاهيتا', [170]) : entry));
    const a = compareToTruth(page, wrongFaheeta).results;
    const b = compareToTruth(page, wrongFaheeta).results;
    const both = compareTwoReads(a, b);
    assert.equal(both.agreedWrong, 1);
    assert.equal(both.disagreed, 0);
    assert.match(describeAgreedWrong(both.rows.find((row) => row.state === 'agreed-wrong')), /وجبه فاهيتا \| printed 160 \| both reads wrong: read 1 showed 170, read 2 showed 170/);
    const mixed = compareTwoReads(a, compareToTruth(page, right).results);
    assert.equal(mixed.agreedWrong, 0);
    assert.equal(mixed.disagreed, 1);
    assert.equal(mixed.rows.find((row) => row.state === 'disagreed').name, 'وجبه فاهيتا');
  }],
  ['two reads that differ in a wrong price are disagreed, not agreed-wrong', () => {
    const page = truth['1'];
    const right = page.map(([name, prices]) => sized(name, prices));
    const at = (price) => right.map((entry) => (entry.name.ar === 'سجق' ? sized('سجق', [price]) : entry));
    const both = compareTwoReads(compareToTruth(page, at(50)).results, compareToTruth(page, at(55)).results);
    assert.equal(both.agreedWrong, 0);
    assert.equal(both.disagreed, 1);
  }],
  ['a row one read paired and the other did not is a disagreement; neither pairing it is unread', () => {
    const page = truth['1'];
    const right = page.map(([name, prices]) => sized(name, prices));
    const without = (name) => right.filter((entry) => entry.name.ar !== name);
    const one = compareTwoReads(compareToTruth(page, right).results, compareToTruth(page, without('سجق')).results);
    assert.equal(one.rows.find((row) => row.name === 'سجق').state, 'disagreed');
    const none = compareTwoReads(compareToTruth(page, without('سجق')).results, compareToTruth(page, without('سجق')).results);
    assert.equal(none.rows.find((row) => row.name === 'سجق').state, 'unread');
  }],
  ['reads of different pages are refused rather than compared', () => {
    assert.throws(() => compareTwoReads(compareToTruth(truth['1'], []).results, compareToTruth(truth['2'], []).results));
  }],
  ['a disagreement alone does not fail the gate, and it is counted on the gate line', () => {
    const outcome = gateOutcome({ agreedWrong: 0, disagreed: 3, stale: 0, gateRan: 2, pagesWanted: 2 });
    assert.equal(outcome.result, 'pass');
    assert.match(outcome.detail.join('; '), /3 row\(s\) the two reads disagreed on \(reported, not failed\)/);
  }],
  ['a stale entry needs every read to be right: one wrong read keeps it', () => {
    const page = truth['1'];
    const known = [{ name: 'بول شيدر', printed: 25, reads: 20, why: 'x' }];
    const reading = (price) => page.map(([name, prices]) => sized(name, name === 'بول شيدر' ? [price] : prices));
    const wrongRead = compareToTruth(page, reading(20), known).results;
    const rightRead = compareToTruth(page, reading(25), known).results;
    assert.equal(checkKnown(known, wrongRead, rightRead).stale.length, 0);
    assert.equal(checkKnown(known, rightRead, rightRead).stale.length, 1);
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
  ['a name the model garbled is still paired by position, so its price is checked', () => {
    const reading = preview.map((entry) => (entry.name.ar === 'وحيه اوبا' ? { ...entry, name: { ar: 'xx' } } : entry));
    const { failures } = compareToTruth(truth['1'], reading);
    assert.ok(failures.some((entry) => entry.name === 'وجبه اوبا'));
  }],
];

// The script itself, against a local worker that answers /extract from a list,
// so the two-read path is run for real and not only the functions under it.
const pageOne = truth['1'];
const asDraft = (rows) => ({
  status: 'draft',
  items: rows.map((entry) => ({ ...entry, category: { ar: 'قسم' } })),
  counts: { items: rows.length, categories: 1, flagged: 0, unreadable: 0, needs_translation: 0 },
  chunks: [{ chunk: 1, items: rows.length }],
  partial: false,
});
// the two page-1 rows the known-wrong list excuses keep their listed misreads
const listed = { 'بول شيدر': 20, 'وجبه اوبا': 160 };
const reading = (faheeta) => pageOne.map(([name, prices]) => sized(name, name === 'وجبه فاهيتا' ? [faheeta] : name in listed ? [listed[name]] : prices));

async function runScript(drafts) {
  let served = 0;
  const server = createServer((request, response) => {
    request.resume();
    request.on('end', () => {
      const draft = drafts[Math.min(served, drafts.length - 1)];
      served += 1;
      response.writeHead(200, { 'content-type': 'application/json' });
      response.end(JSON.stringify(draft));
    });
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}`;
  const child = spawn(
    process.execPath,
    [join(here, 'photo-report.mjs'), '--url', url, '--image', join(here, 'fixtures/real/opa-page1.jpg'), '--truth', join(here, '../../../web/tests/fixtures/menus/opa-truth.json'), '--strict'],
    { stdio: ['ignore', 'pipe', 'pipe'] },
  );
  let stdout = '';
  child.stdout.on('data', (chunk) => { stdout += chunk; });
  const status = await new Promise((resolve) => child.on('close', resolve));
  server.close();
  return { status, stdout, served };
}

cases.push(
  ['end to end: the same wrong price in both reads fails the build and names the row and both readings', async () => {
    const run = await runScript([asDraft(reading(170))]);
    assert.equal(run.served, 2, 'each page is read exactly twice');
    assert.equal(run.status, 1);
    assert.match(run.stdout, /WRONG IN BOTH\s+وجبه فاهيتا \| printed 160 \| both reads wrong: read 1 showed 170, read 2 showed 170/);
    assert.match(run.stdout, /PRICE_GATE result=fail strict=yes pages_compared=1\/1 agreed_right=\d+ agreed_wrong=1 disagreed=0 unread=0 stale_known=0/);
  }],
  ['end to end: a wrong read followed by a right one passes and is counted as a disagreement', async () => {
    const run = await runScript([asDraft(reading(170)), asDraft(reading(160))]);
    assert.equal(run.served, 2);
    assert.equal(run.status, 0);
    assert.match(run.stdout, /disagreed\s+وجبه فاهيتا \| printed 160 \| read 1 170 \| read 2 160/);
    assert.match(run.stdout, /PRICE_GATE result=pass strict=yes pages_compared=1\/1 agreed_right=\d+ agreed_wrong=0 disagreed=1 unread=0 stale_known=0/);
  }],
  ['end to end: two right reads pass with nothing disagreed', async () => {
    const run = await runScript([asDraft(reading(160))]);
    assert.equal(run.status, 0);
    assert.match(run.stdout, /agreed_wrong=0 disagreed=0 unread=0 stale_known=0/);
  }],
);

let failed = 0;
for (const [name, check] of cases) {
  try {
    await check();
    console.log(`ok   ${name}`);
  } catch (error) {
    failed += 1;
    console.error(`FAIL ${name}\n${error instanceof Error ? error.message : error}`);
  }
}
if (failed > 0) process.exit(1);
console.log(`${cases.length} gate cases passed`);
