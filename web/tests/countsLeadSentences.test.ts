import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { countNoun } from '../src/features/admin-ops/domain/counts-copy.ts';
import { arCustomers } from '../src/i18n/ar-customers.ts';
import { arCustomersPlain } from '../src/i18n/ar-customers-plain.ts';
import { enCustomers } from '../src/i18n/en-customers.ts';
import { enCustomersPlain } from '../src/i18n/en-customers-plain.ts';
import { customersLead } from '../src/features/admin-customers/presentation/plain-customers.ts';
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

const customersFmt = (t: (key: string, vars?: Vars) => string, locale: 'ar' | 'en') => ({
  count: (value: number) => String(value),
  countNoun: (value: number, noun: 'customer' | 'order' | 'day' | 'lastDays' | 'flaggedGroup' | 'refusedOrder') =>
    countNoun(t, locale, value, noun),
});

const customersPage = (flagged: number, shown: number, total: number) =>
  ({
    flagAt: 3,
    windowDays: 30,
    total,
    limit: 20,
    offset: 0,
    rows: Array.from({ length: shown }, (_, i) => ({ id: `c${i}`, flagged: i < flagged })),
  }) as never;

test('the customers lead reads right at every plural boundary in Arabic', () => {
  const cases: Array<[number, number, string]> = [
    [1, 1, 'الصفحة دي فيها 1 من 57 عميل. واحد منهم رفض 3 طلبات أو أكتر في آخر 30 يوم.'],
    [2, 2, 'الصفحة دي فيها 2 من 57 عميل. اتنين منهم رفضوا 3 طلبات أو أكتر في آخر 30 يوم.'],
    [3, 3, 'الصفحة دي فيها 3 من 57 عميل. 3 منهم رفضوا 3 طلبات أو أكتر في آخر 30 يوم.'],
    [11, 11, 'الصفحة دي فيها 11 من 57 عميل. 11 منهم رفض 3 طلبات أو أكتر في آخر 30 يوم.'],
  ];
  for (const [flagged, shown, want] of cases) {
    const lead = customersLead(customersPage(flagged, shown, 57), customersFmt(ar, 'ar'));
    assert.equal(ar(lead.key, lead.vars), want, `customers lead at ${flagged}`);
  }
});

test('the customers lead keeps the flagged group out of the sentence when nobody is flagged', () => {
  const lead = customersLead(customersPage(0, 2, 12), customersFmt(ar, 'ar'));
  assert.equal(
    ar(lead.key, lead.vars),
    'الصفحة دي فيها 2 من 12 عميل. مفيش حد فيهم متعلم عليه بسبب الرفض دلوقتي.',
  );
});

test('the customers lead reads right in English at one, two and eleven flagged', () => {
  const cases: Array<[number, string]> = [
    [1, 'This page shows 1 of 57 customers. 1 of them refused 3 orders or more in the last 30 days.'],
    [2, 'This page shows 2 of 57 customers. 2 of them refused 3 orders or more in the last 30 days.'],
    [11, 'This page shows 11 of 57 customers. 11 of them refused 3 orders or more in the last 30 days.'],
  ];
  for (const [flagged, want] of cases) {
    const lead = customersLead(customersPage(flagged, flagged, 57), customersFmt(en, 'en'));
    assert.equal(en(lead.key, lead.vars), want, `customers lead at ${flagged}`);
  }
});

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
  assert.equal(
    arCustomersText('admin.customers.subtitle', { countOrders: countNoun(ar, 'ar', 2, 'refusedOrder'), days: countNoun(ar, 'ar', 90, 'lastDays') }),
    'العملاء اللي طلبوا قبل كده. العميل بيتعلّم عند طلبين مرفوضين أو أكتر في آخر 90 يوم.',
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
  assert.equal(hint(arTile, 'ar', 1), 'رفضوا طلب واحد أو أكتر في آخر يوم');
  assert.equal(hint(arTile, 'ar', 2), 'رفضوا طلبين أو أكتر في آخر 90 يوم');
  assert.equal(hint(arTile, 'ar', 11), 'رفضوا 11 طلب أو أكتر في آخر 90 يوم');
  assert.equal(hint(enTile, 'en', 1), 'Refused 1 order or more in the last day');
  assert.equal(hint(enTile, 'en', 2), 'Refused 2 orders or more in the last 90 days');
});

// The row badge says the whole rule, not just the number: it carries the noun
// and the window, because "2 refused orders" without the window is a different
// promise from the one the list makes. The older-refusals line is gone (0090:
// lifetime counts belong on a detail page), so its key is gone from both
// languages too and cannot come back with a stale number.
test('the row badge carries its noun and its window, and the older line is gone', () => {
  const flagged = (locale: 'ar' | 'en', at: number) => {
    const [t, nouns] = locale === 'ar' ? [arCustomersText, ar] : [enCustomersText, en];
    return t('admin.customers.flagged', {
      countOrders: countNoun(nouns, locale, at, 'refusedOrder'),
      days: countNoun(nouns, locale, 90, 'lastDays'),
    });
  };
  assert.equal(flagged('ar', 1), 'معلَّم: طلب واحد مرفوض أو أكتر في آخر 90 يوم');
  assert.equal(flagged('ar', 2), 'معلَّم: طلبين مرفوضين أو أكتر في آخر 90 يوم');
  assert.equal(flagged('ar', 11), 'معلَّم: 11 طلب مرفوض أو أكتر في آخر 90 يوم');
  assert.equal(flagged('en', 1), 'Flagged: 1 refused order or more in the last 90 days');
  assert.equal(flagged('en', 2), 'Flagged: 2 refused orders or more in the last 90 days');
  assert.equal(arCustomersText('admin.customers.olderRefusals', {}), 'admin.customers.olderRefusals');
  assert.equal(enCustomersText('admin.customers.olderRefusals', {}), 'admin.customers.olderRefusals');
});

// Both refusal figures on the row now count orders, and each says its own
// period: the card's other number is all time, this one is the window.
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

