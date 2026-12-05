// The stuck sentence when a clause is zero and the total is not.
//
// countsCopy.test.ts sets all four counts to the same number, so the only zero
// it renders is the all-zero sentence, which cannot reach the screen: the
// leading count is stuck orders and the clauses are parts, so they move apart.
// That file is also at the 350-line cap, which is why this case lives here.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { stuckLead } from '../src/features/admin-ops/domain/counts-copy.ts';

type Vars = Record<string, string | number>;
const reader = (dict: Record<string, string>) => (key: string, vars?: Vars) =>
  (dict[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? `{${name}}`));

const ar = reader(arCountsPlural);
const en = reader(enCountsPlural);

test('one zero clause inside a sentence that is not zero reads right in Arabic', () => {
  assert.equal(
    stuckLead(ar, 'ar', { stuck: 4, vendor: 0, rider: 5, customer: 1 }),
    '4 طلبات واقفة. ولا واحد مستني المحل، 5 مستنيين الطيار، واحد مستني العميل.',
  );
});

test('one zero clause inside a sentence that is not zero reads right in English', () => {
  // the capital on "None" is right here only because the vendor clause leads
  assert.equal(
    stuckLead(en, 'en', { stuck: 4, vendor: 0, rider: 5, customer: 1 }),
    '4 orders are stuck. None are waiting on the vendor, 5 are waiting on the rider, 1 is waiting on the customer.',
  );
});

test('two zero clauses in one sentence read right in both languages', () => {
  assert.equal(
    stuckLead(ar, 'ar', { stuck: 2, vendor: 0, rider: 2, customer: 0 }),
    'طلبين واقفين. ولا واحد مستني المحل، اتنين مستنيين الطيار، ولا واحد مستني العميل.',
  );
  assert.equal(
    stuckLead(en, 'en', { stuck: 2, vendor: 0, rider: 2, customer: 0 }),
    '2 orders are stuck. None are waiting on the vendor, 2 are waiting on the rider, none are waiting on the customer.',
  );
});

test('a zero clause beside an eleven reads right in both languages', () => {
  // the many singular and the word in the same sentence, which the boundary list
  // exercises only with every count equal
  assert.equal(
    stuckLead(ar, 'ar', { stuck: 11, vendor: 11, rider: 0, customer: 11 }),
    '11 طلب واقف. 11 مستني المحل، ولا واحد مستني الطيار، 11 مستني العميل.',
  );
  assert.equal(
    stuckLead(en, 'en', { stuck: 11, vendor: 11, rider: 0, customer: 11 }),
    '11 orders are stuck. 11 are waiting on the vendor, none are waiting on the rider, 11 are waiting on the customer.',
  );
});
