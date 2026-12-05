// Dispatch counts parts, and the noun has to carry the count: Arabic has one,
// two, a few (3-10) and many forms, so "3 جزء" reads wrong where «3 أجزاء» is
// right. The three sentences that name a part count must take a label from here
// instead of a bare number before a hardcoded noun.
import test from 'node:test';
import assert from 'node:assert/strict';
import { formatPartsLabel } from '../src/lib/format.ts';

const dict: Record<string, string> = {
  'admin.dispatch.part.one': '1 part',
  'admin.dispatch.part.two': '2 parts',
  'admin.dispatch.part.few': '{count} parts',
  'admin.dispatch.part.many': '{count} parts',
};
const ar: Record<string, string> = {
  'admin.dispatch.part.one': 'جزء واحد',
  'admin.dispatch.part.two': 'جزأين',
  'admin.dispatch.part.few': '{count} أجزاء',
  'admin.dispatch.part.many': '{count} جزءًا',
};
const t = (table: Record<string, string>) =>
  (key: string, vars?: Record<string, string | number>) => {
    const raw = table[key];
    if (raw === undefined) throw new Error(`missing key ${key}`);
    return raw.replace(/\{(\w+)\}/g, (_, name: string) => String(vars?.[name] ?? ''));
  };

test('English reads one part and many parts, with Western digits', () => {
  assert.equal(formatPartsLabel(1, 'en', t(dict)), '1 part');
  assert.equal(formatPartsLabel(2, 'en', t(dict)), '2 parts');
  assert.equal(formatPartsLabel(11, 'en', t(dict)), '11 parts');
});

test('Arabic picks one, two, few and many', () => {
  assert.equal(formatPartsLabel(1, 'ar', t(ar)), 'جزء واحد');
  assert.equal(formatPartsLabel(2, 'ar', t(ar)), 'جزأين');
  assert.equal(formatPartsLabel(3, 'ar', t(ar)), '3 أجزاء');
  assert.equal(formatPartsLabel(10, 'ar', t(ar)), '10 أجزاء');
  assert.equal(formatPartsLabel(11, 'ar', t(ar)), '11 جزءًا');
});

test('no label leaves a bare count in front of the noun', () => {
  for (const count of [0, 1, 2, 3, 10, 11, 25]) {
    for (const [locale, table] of [['en', dict], ['ar', ar]] as const) {
      const label = formatPartsLabel(count, locale, t(table));
      assert.ok(label.length > 0);
      assert.ok(!/^\d+\s*$/.test(label), `${locale} ${count} gave only a number`);
    }
  }
});
