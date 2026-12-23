import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  editOf,
  validateVendorEdit,
  vendorFailureFor,
  type AdminVendor,
  type VendorEdit,
} from '../src/features/admin-vendors/domain/vendors.ts';
import {
  confirmsRemoval,
  removalFailureFor,
} from '../src/features/admin-vendors/domain/vendor-removal.ts';
import { adminVendorsRepository as demo } from '../src/features/admin-vendors/data/mock-vendors-repository.ts';

const EDIT: VendorEdit = {
  nameAr: 'سوبر ماركت النور',
  nameEn: 'El Nour Supermarket',
  typeCode: 'supermarket',
  deliveryMode: 'platform_riders',
};

test('an edit needs both names, a type the console offers and a delivery mode', () => {
  assert.equal(validateVendorEdit(EDIT), null);
  assert.equal(validateVendorEdit({ ...EDIT, nameAr: '   ' }), 'invalid');
  assert.equal(validateVendorEdit({ ...EDIT, nameEn: '' }), 'invalid');
  // a type the console does not offer is refused before the database is asked
  assert.equal(
    validateVendorEdit({ ...EDIT, typeCode: 'pharmacy' as VendorEdit['typeCode'] }),
    'invalid',
  );
  assert.equal(
    validateVendorEdit({ ...EDIT, deliveryMode: 'drone' as VendorEdit['deliveryMode'] }),
    'invalid',
  );
});

test('the edit starts from the row, so a save that touched nothing is not a change', () => {
  const vendor: AdminVendor = {
    id: 'v1',
    slug: 'el-nour',
    nameAr: 'سوبر ماركت النور',
    nameEn: 'El Nour Supermarket',
    typeCode: 'supermarket',
    status: 'active',
    deliveryMode: 'own_riders',
    isBusy: false,
    branchCount: 1,
    staffCount: 1,
    ordersToday: 0,
    ordersTodayCancelled: 0,
  };
  assert.deepEqual(editOf(vendor), {
    nameAr: vendor.nameAr,
    nameEn: vendor.nameEn,
    typeCode: vendor.typeCode,
    deliveryMode: vendor.deliveryMode,
  });
  // the slug is not part of an edit: it is the address the shop is known by
  assert.equal('slug' in editOf(vendor), false);
});

test('the database refusals map to the sentence the screen shows', () => {
  assert.equal(vendorFailureFor({ code: '42501' }), 'notAllowed');
  assert.equal(vendorFailureFor({ message: 'vendor:not_found' }), 'notFound');
  assert.equal(vendorFailureFor({ message: 'vendor:has_orders' }), 'hasOrders');
  assert.equal(vendorFailureFor({ message: 'vendor:has_promos' }), 'hasPromos');
  assert.equal(vendorFailureFor({ message: 'vendor:has_riders' }), 'hasRiders');
  assert.equal(vendorFailureFor({ message: 'vendor:bad_type' }), 'invalid');
  assert.equal(vendorFailureFor({ message: 'vendor:bad_delivery_mode' }), 'invalid');
});

test('the removal function\u2019s codes map to the sentence the sheet shows', () => {
  assert.equal(removalFailureFor('has_orders'), 'hasOrders');
  assert.equal(removalFailureFor('has_promos'), 'hasPromos');
  assert.equal(removalFailureFor('has_riders'), 'hasRiders');
  assert.equal(removalFailureFor('not_admin'), 'notAllowed');
  assert.equal(removalFailureFor('vendor_not_found'), 'notFound');
  assert.equal(removalFailureFor('anything_else'), 'failed');
});

test('the removal needs the shop\u2019s name typed, not a click', () => {
  assert.equal(confirmsRemoval('', 'Pizza Corner'), false);
  assert.equal(confirmsRemoval('   ', 'Pizza Corner'), false);
  assert.equal(confirmsRemoval('pizza', 'Pizza Corner'), false);
  assert.equal(confirmsRemoval('Pizza Corner', 'Pizza Corner'), true);
  // the same name typed in another case or with a spare space is the same name
  assert.equal(confirmsRemoval('  pizza corner ', 'Pizza Corner'), true);
  // and so is the other language the shop is known by
  assert.equal(confirmsRemoval('بيتزا كورنر', 'Pizza Corner', 'بيتزا كورنر'), true);
  // the letter variants people mix are the same letter
  assert.equal(confirmsRemoval('بيتزا كورنر', 'بيتزا كورنر'), true);
  assert.equal(confirmsRemoval('بيتزا كورنر', 'بيتزا كرنر'), false);
});

test('a demo build edits the row it shows and keeps its slug', async () => {
  const before = await demo.list();
  const row = before[0];
  assert.ok(row);
  await demo.edit(row.id, { ...editOf(row), nameEn: 'Renamed Shop', typeCode: 'market' });
  const after = (await demo.list()).find((vendor) => vendor.id === row.id);
  assert.equal(after?.nameEn, 'Renamed Shop');
  assert.equal(after?.typeCode, 'market');
  assert.equal(after?.slug, row.slug);
});

test('a demo build removes the row and reports no login', async () => {
  const rows = await demo.list();
  const row = rows[rows.length - 1];
  assert.ok(row);
  const outcome = await demo.remove(row.id);
  assert.deepEqual(outcome, { loginsRemoved: [], loginsKept: [] });
  assert.equal((await demo.list()).some((vendor) => vendor.id === row.id), false);
});
