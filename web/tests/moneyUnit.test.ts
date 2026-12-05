// One Arabic money unit (Ali, Telegram 61829908: جنيه) and one place money
// becomes text: formatMoney next to formatAmountFromPiasters. This guards the
// split that had settlements reading ج.م and growth reading جنيه.
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';
import { formatMoney } from '../src/lib/format.ts';
import { ar } from '../src/i18n/ar.ts';
import { en } from '../src/i18n/en.ts';

test('money is the amount then the localized unit', () => {
  assert.equal(formatMoney(150000, 'en', 'EGP'), '1,500 EGP');
  assert.equal(formatMoney(150000, 'ar', 'جنيه'), '1,500 جنيه');
  assert.equal(formatMoney(12550, 'ar', 'جنيه'), '125.50 جنيه');
  assert.equal(formatMoney(0, 'en', 'EGP'), '0 EGP');
  assert.equal(formatMoney(-4500, 'ar', 'جنيه'), '-45 جنيه');
});

test('the dictionaries carry one Arabic unit', () => {
  assert.equal(ar['common.egp'], 'جنيه');
  assert.equal(en['common.egp'], 'EGP');
});

test('no dictionary still prints the old Arabic abbreviation', () => {
  const files = readdirSync('src/i18n').filter((file) => /^ar(-[a-z0-9-]+)?\.ts$/.test(file));
  const offenders = files.filter((file) => readFileSync(`src/i18n/${file}`, 'utf8').includes('ج.م'));
  assert.deepEqual(offenders, []);
});

test('no dictionary carries a second money-unit key', () => {
  const files = readdirSync('src/i18n').filter((file) => /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file));
  const unitKeys = files.flatMap((file) =>
    [...readFileSync(`src/i18n/${file}`, 'utf8').matchAll(/^ {2}'([^']*\.egp)':/gm)].map((match) => match[1]),
  );
  assert.deepEqual(unitKeys, ['common.egp', 'common.egp']);
});
