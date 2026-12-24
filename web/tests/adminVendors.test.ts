import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  countByStatus,
  filterVendors,
  normalizeSearch,
  type AdminVendor,
} from '../src/features/admin-vendors/domain/vendors.ts';

const vendor = (over: Partial<AdminVendor>): AdminVendor => ({
  id: 'v',
  slug: 'v',
  staffCount: 1,
  nameAr: 'اسم',
  nameEn: 'Name',
  typeCode: 'restaurant',
  status: 'active',
  deliveryMode: 'platform_riders',
  autoConfirm: false,
  isBusy: false,
  phones: [],
  branchCount: 1,
  ordersToday: 0,
  ordersTodayCancelled: 0,
  ...over,
});

test('search folds Arabic letter variants, so أ matches ا and ة matches ه', () => {
  assert.equal(normalizeSearch('  أبو  طارقة '), normalizeSearch('ابو طارقه'));
  const found = filterVendors([vendor({ id: 'a', nameAr: 'أبو طارق' })], { status: 'all', query: 'ابو' });
  assert.equal(found.length, 1);
});

test('search matches the English name too, ignoring case', () => {
  const found = filterVendors([vendor({ nameEn: 'Pizza Corner' })], { status: 'all', query: 'CORNER' });
  assert.equal(found.length, 1);
});

test('status filter narrows the list; all keeps everyone', () => {
  const list = [vendor({ id: 'a' }), vendor({ id: 'b', status: 'suspended' })];
  assert.equal(filterVendors(list, { status: 'suspended', query: '' }).length, 1);
  assert.equal(filterVendors(list, { status: 'all', query: '' }).length, 2);
});

test('order: active, then draft, then suspended, then by name', () => {
  const list = [
    vendor({ id: 's', status: 'suspended', nameEn: 'A' }),
    vendor({ id: 'z', nameEn: 'Zed' }),
    vendor({ id: 'd', status: 'draft', nameEn: 'B' }),
    vendor({ id: 'a', nameEn: 'Alpha' }),
  ];
  assert.deepEqual(filterVendors(list, { status: 'all', query: '' }).map((v) => v.id), ['a', 'z', 'd', 's']);
});

test('counts are per status and cover every vendor', () => {
  const counts = countByStatus([vendor({}), vendor({}), vendor({ status: 'draft' })]);
  assert.deepEqual(counts, { all: 3, active: 2, draft: 1, suspended: 0 });
});
