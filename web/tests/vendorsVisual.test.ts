import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminVendor } from '../src/features/admin-vendors/domain/vendors.ts';
import {
  busiestVendors,
  vendorStatusHint,
  vendorsLead,
} from '../src/features/admin-vendors/presentation/plain-vendors.ts';

const f = { count: (value: number) => String(value) };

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
    branchCount: 1,
    staffCount: 1,
    ordersToday: 0,
    ...over,
  };
}

test('the lead says how many vendors can take orders', () => {
  const lead = vendorsLead({ all: 12, active: 9, draft: 2, suspended: 1 }, f);
  assert.equal(lead.key, 'admin.plain.vendors.lead');
  assert.deepEqual(lead.vars, { total: '12', active: '9', draft: '2', suspended: '1' });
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
