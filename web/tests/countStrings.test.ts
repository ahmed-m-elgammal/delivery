// The count guard has to see every key a call can supply, not only the first
// one it reads. `leadNoLate` and `lead` arrive through one ternary, and a guard
// that took the first literal and stopped passed the broken one in silence -
// which is the failure that makes a guard worse than nothing.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

const SCRIPT = join(process.cwd(), 'scripts', 'check-count-callsites.mjs');

const DICTIONARY = [
  "  'admin.ops.timing.lead': '{delivered} طلب اتسلّم، {late} منهم اتأخروا.',",
  "  'admin.ops.timing.leadNoLate': '{delivered} طلب اتسلّم.',",
].join('\n');

const CALL = (delivered: string, late: string) =>
  [
    'export const leadOf = (t: T, overall: Overall, countNoun: Noun) =>',
    "  t(overall.lateShare === null ? 'admin.ops.timing.leadNoLate' : 'admin.ops.timing.lead', {",
    `    delivered: ${delivered},`,
    `    late: ${late},`,
    '  });',
  ].join('\n');

function tree(call: string, dictionary = DICTIONARY) {
  const root = mkdtempSync(join(tmpdir(), 'count-check-'));
  mkdirSync(join(root, 'src', 'i18n'), { recursive: true });
  mkdirSync(join(root, 'src', 'features'), { recursive: true });
  writeFileSync(join(root, 'src', 'i18n', 'ar-ops.ts'), `export const ar = {\n${dictionary}\n};\n`);
  writeFileSync(join(root, 'src', 'features', 'TimingCard.tsx'), `${call}\n`);
  // each fixture carries its own exception list, empty by default: the shipped
  // list names keys this tree does not have, and every one of those would be a
  // stale exception, which the check now fails on
  writeFileSync(join(root, 'exceptions.mjs'), 'export const EXCEPTIONS = new Map();\n');
  return root;
}

function run(root: string) {
  try {
    const stdout = execFileSync('node', [SCRIPT, root, join(root, 'exceptions.mjs')], {
      encoding: 'utf8',
      stdio: 'pipe',
    });
    return { status: 0, output: stdout };
  } catch (error) {
    const failed = error as { status?: number; stdout?: string; stderr?: string };
    return { status: failed.status ?? 1, output: `${failed.stdout ?? ''}${failed.stderr ?? ''}` };
  }
}

test('a comment inside the arguments does not hide the call site', () => {
  const commented = [
    'export const leadOf = (t: T, overall: Overall) =>',
    "  t('admin.ops.timing.lead', {",
    '    // the delivered count, agreed below',
    '    delivered: formatCount(overall.delivered),',
    '    late: formatCount(overall.late),',
    '  });',
  ].join('\n');
  const oneKey = "  'admin.ops.timing.lead': '{delivered} طلب اتسلّم، {late} منهم اتأخروا.',";
  const result = run(tree(commented, oneKey));

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /admin\.ops\.timing\.lead\b/);
  assert.match(result.output, /TimingCard\.tsx/, 'the call site is read, not written off');
  assert.doesNotMatch(result.output, /no call site/);
});

const TEMPLATE_DICTIONARY = [
  "  'admin.money.settle.vendor.lead': '{total} من {all} محل.',",
].join('\n');

const TEMPLATE_CALL = (total: string) =>
  [
    'export const leadOf = (t: T, type: SettleType, all: number, money: Money) =>',
    '  t(`admin.money.settle.${type}.lead`, {',
    `    total: ${total},`,
    "    all: countNoun(all, 'vendor'),",
    '  });',
  ].join('\n');

test('a template key with a hole finds its call site, and a money slot passes', () => {
  const result = run(tree(TEMPLATE_CALL('money(50000)'), TEMPLATE_DICTIONARY));

  assert.equal(result.status, 0, result.output);
  assert.doesNotMatch(result.output, /no call site/);
});

test('the same template key goes red when a bare count lands in the money slot', () => {
  const result = run(tree(TEMPLATE_CALL('all'), TEMPLATE_DICTIONARY));

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /\{total\}/);
});

test('both keys of one ternary are read, and both bare counts fail', () => {
  const result = run(tree(CALL('formatCount(overall.delivered)', 'formatCount(overall.late)')));

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /admin\.ops\.timing\.leadNoLate/);
  assert.match(result.output, /admin\.ops\.timing\.lead\b/);
});

test('the same two keys pass when the call agrees its nouns', () => {
  const result = run(tree(CALL("countNoun(overall.delivered, 'order')", "countNoun(overall.late, 'order')")));

  assert.equal(result.status, 0, result.output);
  assert.match(result.output, /counts OK/);
});

test('a key no call site supplies is reported, not passed', () => {
  const root = tree(CALL("countNoun(overall.delivered, 'order')", "countNoun(overall.late, 'order')"));
  writeFileSync(join(root, 'src', 'features', 'TimingCard.tsx'), 'export const unused = 1;\n');
  const result = run(root);

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /no call site/);
});

test('a dictionary written with double quotes is read, not skipped', () => {
  const doubleQuoted = [
    '  "admin.ops.timing.lead": "{delivered} طلب اتسلّم، {late} منهم اتأخروا.",',
    '  "admin.ops.timing.leadNoLate": "{delivered} طلب اتسلّم.",',
  ].join('\n');
  const result = run(tree(CALL('formatCount(overall.delivered)', 'formatCount(overall.late)'), doubleQuoted));

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /admin\.ops\.timing\.leadNoLate/);
});

test('a count under a name nobody listed is still a count', () => {
  const call = [
    'export const leadOf = (t: T, overall: Overall) =>',
    "  t('admin.ops.timing.leadNoLate', { howMany: formatCount(overall.delivered) });",
  ].join('\n');
  const dictionary = '  \'admin.ops.timing.leadNoLate\': \'{howMany} طلب اتسلّم.\',';
  const result = run(tree(call, dictionary));

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /admin\.ops\.timing\.leadNoLate/);
});

test('an exception for a key that carries no count fails the check, it does not warn', () => {
  // An exemption nothing needs is how the next person inherits a wrong reason.
  // The check has to stop, not print a note and pass.
  const root = tree(CALL("countNoun(overall.delivered, 'order')", "countNoun(overall.late, 'order')"));
  writeFileSync(
    join(root, 'exceptions.mjs'),
    "export const EXCEPTIONS = new Map([['admin.ops.timing.leadNone', 'a reason that is no longer true']]);",
  );

  const result = run(root);

  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /no longer interpolates a count/);
  assert.match(result.output, /admin\.ops\.timing\.leadNone/);
});
