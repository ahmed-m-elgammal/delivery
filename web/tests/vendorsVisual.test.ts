import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { arVendorsPlain } from '../src/i18n/ar-vendors-plain.ts';
import { enVendorsPlain } from '../src/i18n/en-vendors-plain.ts';
import type { AdminVendor } from '../src/features/admin-vendors/domain/vendors.ts';
import {
  busiestVendors,
  vendorStatusHint,
  vendorsLead,
} from '../src/features/admin-vendors/presentation/plain-vendors.ts';

type Vars = Record<string, string | number>;
const reader = (dict: Record<string, string>) => (key: string, vars?: Vars) =>
  (dict[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? `{${name}}`));
const ar = reader({ ...arCountsPlural, ...arVendorsPlain });
const en = reader({ ...enCountsPlural, ...enVendorsPlain });

const sentence = (
  counts: { all: number; active: number; draft: number; suspended: number },
  t: typeof ar,
  locale: 'ar' | 'en',
) => {
  const lead = vendorsLead(counts, t, locale);
  return t(lead.key, lead.vars);
};

function vendor(id: string, over: Partial<AdminVendor> = {}): AdminVendor {
  return {
    id,
    slug: id,
    nameAr: `ar-${id}`,
    nameEn: `en-${id}`,
    typeCode: 'restaurant',
    status: 'active',
    deliveryMode: 'platform_riders',
    isBusy: false,
    phones: [],
    autoConfirm: false,
    branchCount: 1,
    staffCount: 1,
    ordersToday: 0,
    ordersTodayCancelled: 0,
    ...over,
  };
}

test('the lead agrees with itself at 1, 2, 3 and 11 in Arabic', () => {
  // one state: the count is said once, in the clause that already carries it
  assert.equal(
    sentence({ all: 1, active: 1, draft: 0, suspended: 0 }, ar, 'ar'),
    'عندك محل واحد بيستقبل طلبات.',
  );
  assert.equal(
    sentence({ all: 2, active: 2, draft: 0, suspended: 0 }, ar, 'ar'),
    'عندك محلين بيستقبلوا طلبات.',
  );
  assert.equal(
    sentence({ all: 5, active: 3, draft: 1, suspended: 1 }, ar, 'ar'),
    'عندك 5 محلات: 3 محلات بيستقبلوا طلبات، ومحل واحد لسه مسودة، ومحل واحد موقوف.',
  );
  assert.equal(
    sentence({ all: 11, active: 9, draft: 0, suspended: 2 }, ar, 'ar'),
    'عندك 11 محل: 9 محلات بيستقبلوا طلبات، ومحلين موقوفين.',
  );
});

test('a count of one never takes a plural, and a zero clause never appears', () => {
  for (let n = 0; n <= 12; n += 1) {
    const text = sentence({ all: n, active: n, draft: n, suspended: n }, ar, 'ar');
    if (n === 0) continue;
    assert.ok(!/و0 |، و0|0 محل لسه|0 محل موقوف/.test(text), text);
    if (n === 1) {
      assert.ok(!/1 محلات|1 محل بيستقبلوا|1 موقوفين/.test(text), text);
      assert.ok(text.includes('محل واحد بيستقبل طلبات'), text);
    }
  }
  // one state at zero in a two-state sentence
  assert.equal(
    sentence({ all: 3, active: 3, draft: 0, suspended: 0 }, ar, 'ar'),
    'عندك 3 محلات بيستقبلوا طلبات.',
  );
});

test('the lead says how many vendors can take orders', () => {
  const lead = vendorsLead({ all: 12, active: 9, draft: 2, suspended: 1 }, en, 'en');
  assert.equal(lead.key, 'admin.plain.vendors.lead');
  assert.equal(lead.vars.total, '12 vendors');
  assert.equal(lead.vars.list, '9 vendors taking orders, 2 vendors not live yet and 1 vendor suspended');
  assert.equal(
    sentence({ all: 1, active: 1, draft: 0, suspended: 0 }, en, 'en'),
    'You have 1 vendor taking orders.',
  );
  // the composed sentence, not only the key and the vars: both languages state
  // the population before the split, and the English clause carries its noun, so
  // the word repeats
  assert.equal(
    sentence({ all: 12, active: 9, draft: 2, suspended: 1 }, en, 'en'),
    'You have 12 vendors: 9 vendors taking orders, 2 vendors not live yet and 1 vendor suspended.',
  );
  assert.equal(
    sentence({ all: 5, active: 3, draft: 1, suspended: 1 }, ar, 'ar'),
    'عندك 5 محلات: 3 محلات بيستقبلوا طلبات، ومحل واحد لسه مسودة، ومحل واحد موقوف.',
  );
  // the one-state sentence has its own key, so the stutter cannot come back
  // through a template that still prints the total in front of the clause
  assert.equal(vendorsLead({ all: 1, active: 1, draft: 0, suspended: 0 }, ar, 'ar').key, 'admin.plain.vendors.leadSolo');
  assert.equal(vendorsLead({ all: 3, active: 2, draft: 1, suspended: 0 }, ar, 'ar').key, 'admin.plain.vendors.lead');
});

test('each status gets its own plain line, and busy is called out', () => {
  assert.equal(vendorStatusHint(vendor('a')), 'admin.plain.vendors.hint.active');
  assert.equal(vendorStatusHint(vendor('b', { isBusy: true })), 'admin.plain.vendors.hint.busy');
  assert.equal(vendorStatusHint(vendor('c', { status: 'draft' })), 'admin.plain.vendors.hint.draft');
  assert.equal(
    vendorStatusHint(vendor('d', { status: 'suspended' })),
    'admin.plain.vendors.hint.suspended',
  );
});

test('a suspended vendor is not called busy', () => {
  assert.equal(
    vendorStatusHint(vendor('e', { status: 'suspended', isBusy: true })),
    'admin.plain.vendors.hint.suspended',
  );
});

test('the busiest vendors come first and quiet ones are left out', () => {
  const rows = busiestVendors(
    [
      vendor('one', { ordersToday: 3 }),
      vendor('two', { ordersToday: 11 }),
      vendor('three', { ordersToday: 0 }),
    ],
    (row) => row.nameEn,
  );
  assert.deepEqual(rows.map((row) => row.id), ['two', 'one']);
  assert.equal(rows[0]?.value, 11);
});

test('the busiest list stops at six vendors', () => {
  const many = Array.from({ length: 9 }, (_, index) => vendor(`v${index}`, { ordersToday: index + 1 }));
  assert.equal(busiestVendors(many, (row) => row.nameEn).length, 6);
});
