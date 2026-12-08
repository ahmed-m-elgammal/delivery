import assert from 'node:assert/strict';
import { test } from 'node:test';
import { validateNewVendor, vendorFailureFor, type NewVendor } from '../src/features/admin-vendors/domain/vendors.ts';
import { parseVendorRow } from '../src/features/admin-vendors/data/supabase-vendors-repository.ts';

const ok: NewVendor = { typeCode: 'store', slug: 'my-shop', nameAr: 'محل', nameEn: 'Shop', deliveryMode: 'own_riders' };

test('a complete vendor passes, a bad slug or missing name does not', () => {
  assert.equal(validateNewVendor(ok), null);
  assert.equal(validateNewVendor({ ...ok, slug: 'Bad Slug' }), 'invalid');
  assert.equal(validateNewVendor({ ...ok, slug: 'x' }), 'invalid');
  assert.equal(validateNewVendor({ ...ok, nameEn: '  ' }), 'invalid');
});

test('database errors map to the failure the screen words', () => {
  assert.equal(vendorFailureFor({ code: '42501' }), 'notAllowed');
  assert.equal(vendorFailureFor({ code: 'P0001', message: 'vendor:slug_taken' }), 'slugTaken');
  assert.equal(vendorFailureFor({ code: 'P0001', message: 'vendor:needs_staff_and_branch' }), 'needsStaff');
  assert.equal(vendorFailureFor({ code: 'P0001', message: 'vendor:user_not_found' }), 'noUser');
  assert.equal(vendorFailureFor({ message: 'boom' }), 'failed');
});

test('a list row becomes a vendor, counts as numbers', () => {
  const vendor = parseVendorRow({
    id: 'a', slug: 's', type_code: 'market', name: { ar: 'س', en: 'S' }, status: 'draft',
    delivery_mode: 'platform_riders', is_busy: false, branch_count: 1, staff_count: 0, orders_today: 3,
    orders_today_cancelled: 2,
  });
  assert.equal(vendor.nameEn, 'S');
  assert.equal(vendor.ordersToday, 3);
  // 0151: the cancelled ones come through on their own field
  assert.equal(vendor.ordersTodayCancelled, 2);
  assert.equal(vendor.staffCount, 0);
});
