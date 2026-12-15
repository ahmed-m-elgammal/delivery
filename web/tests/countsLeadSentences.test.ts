import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { countNoun } from '../src/features/admin-ops/domain/counts-copy.ts';
import { arCustomers } from '../src/i18n/ar-customers.ts';
import { arCustomersPlain } from '../src/i18n/ar-customers-plain.ts';
import { enCustomers } from '../src/i18n/en-customers.ts';
import { enCustomersPlain } from '../src/i18n/en-customers-plain.ts';
import { ridersLead } from '../src/features/admin-analytics/presentation/plain-analytics.ts';

type Vars = Record<string, string | number>;
const reader = (dict: Record<string, string>) => (key: string, vars?: Vars) =>
  (dict[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? `{${name}}`));

const ar = reader(arCountsPlural);
const en = reader(enCountsPlural);
const arCustomersText = reader(arCustomers);
const arTile = reader(arCustomersPlain);
const enCustomersText = reader(enCustomers);
const enTile = reader(enCustomersPlain);

const economicsOf = (riders: number, each: number) =>
  ({
    riders: Array.from({ length: riders }, (_, i) => ({
      riderId: `r${i}`,
      name: `rider ${i}`,
      deliveries: each,
      earningsPiasters: 10_000,
      commissionPiasters: 5_000,
    })),
  }) as never;

const ridersFmt = (t: (key: string, vars?: Vars) => string, locale: 'ar' | 'en') => ({
  money: (piasters: number) => `${piasters / 100} EGP`,
  count: (value: number) => String(value),
  countNoun: (value: number, noun: 'rider' | 'delivery' | 'hour') => countNoun(t, locale, value, noun),
});

test('the riders sentence agrees the verb with its own count in Arabic', () => {
  const cases: Array<[number, string]> = [
    [1, 'واحد من طيارين المنصة عمل 10 توصيلات وكسب 100 EGP، واحتفظت أنت بـ50 EGP.'],
    [2, 'اتنين من طيارين المنصة عملوا 20 توصيلة وكسبوا 200 EGP، واحتفظت أنت بـ100 EGP.'],
    [3, '3 من طيارين المنصة عملوا 30 توصيلة وكسبوا 300 EGP، واحتفظت أنت بـ150 EGP.'],
    [11, '11 من طيارين المنصة عملوا 110 توصيلة وكسبوا 1100 EGP، واحتفظت أنت بـ550 EGP.'],
  ];
  for (const [riders, want] of cases) {
    const lead = ridersLead(economicsOf(riders, 10), ridersFmt(ar, 'ar'), ar, 'ar');
    assert.equal(ar(lead.key, lead.vars), want, `riders lead at ${riders}`);
  }
});

test('the riders sentence counts deliveries on their own in English', () => {
  const lead = ridersLead(economicsOf(1, 1), ridersFmt(en, 'en'), en, 'en');
  assert.equal(
    en(lead.key, lead.vars),
    '1 platform rider made 1 delivery and earned 100 EGP; you kept 50 EGP.',
  );
});

test('the flagged threshold counts refused orders, not orders', () => {
  const cases: Array<[number, string]> = [
    [1, 'طلب واحد مرفوض'],
    [2, 'طلبين مرفوضين'],
    [3, '3 طلبات مرفوضة'],
    [11, '11 طلب مرفوض'],
  ];
  for (const [count, want] of cases) {
    assert.equal(countNoun(ar, 'ar', count, 'refusedOrder'), want, `refused orders at ${count}`);
  }
  // The subtitle no longer restates the rule: it names the screen, and the
  // threshold is stated once, in the tile hint and the refusals header.
  assert.equal(
    arCustomersText('admin.customers.subtitle', {}),
    'كل اللي طلبوا، ومرات الرفض المسجلة عليهم',
  );
});

// The tile sits directly under the lead and states the same rule, so it has to
// say it the same way: the families are the only thing keeping them together.
test('the flagged tile hint states the same rule as the lead, at every boundary', () => {
  const hint = (tile: (key: string, vars?: Vars) => string, locale: 'ar' | 'en', at: number) => {
    const nouns = locale === 'ar' ? ar : en;
    return tile('admin.plain.customers.tileFlaggedHint', {
      countOrders: countNoun(nouns, locale, at, 'order'),
      days: countNoun(nouns, locale, at === 1 ? 1 : 90, 'lastDays'),
    });
  };
  assert.equal(hint(arTile, 'ar', 1), 'على الصفحة دي، رفضوا طلب واحد أو أكتر في آخر يوم');
  assert.equal(hint(arTile, 'ar', 2), 'على الصفحة دي، رفضوا طلبين أو أكتر في آخر 90 يوم');
  assert.equal(hint(arTile, 'ar', 11), 'على الصفحة دي، رفضوا 11 طلب أو أكتر في آخر 90 يوم');
  assert.equal(hint(enTile, 'en', 1), 'On this page, refused 1 order or more in the last day');
  assert.equal(hint(enTile, 'en', 2), 'On this page, refused 2 orders or more in the last 90 days');
});

// The rule the row badge used to spell out is now stated once, in the refusals
// column header: the number in the cell is the window's count, and the header
// carries the noun and the window so no row has to repeat them.
test('the two refusal labels state their periods', () => {
  const refusals = (locale: 'ar' | 'en', days: number) => {
    const [t, nouns] = locale === 'ar' ? [arCustomersText, ar] : [enCustomersText, en];
    return t('admin.customers.refusals', { days: countNoun(nouns, locale, days, 'lastDays') });
  };
  assert.equal(refusals('en', 90), 'Refusals in the last 90 days');
  assert.equal(refusals('ar', 90), 'مرات رفض في آخر 90 يوم');
  assert.equal(enCustomersText('admin.customers.lost', {}), 'Orders cancelled or refused, all time');
  assert.equal(arCustomersText('admin.customers.lost', {}), 'طلبات اتلغت أو اترفضت، من الأول');
});

