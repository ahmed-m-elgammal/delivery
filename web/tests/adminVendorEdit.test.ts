import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  editOf,
  typeLabel,
  validateVendorEdit,
  vendorFailureFor,
  type AdminVendor,
  type VendorEdit,
} from '../src/features/admin-vendors/domain/vendors.ts';
import { adminVendorsRepository as demo } from '../src/features/admin-vendors/data/mock-vendors-repository.ts';

const EDIT: VendorEdit = {
  nameAr: 'سوبر ماركت النور',
  nameEn: 'El Nour Supermarket',
  typeCode: 'supermarket',
  deliveryMode: 'platform_riders',
  autoConfirm: false,
};

test('an edit needs both names, a type and a delivery mode', () => {
  assert.equal(validateVendorEdit(EDIT), null);
  assert.equal(validateVendorEdit({ ...EDIT, nameAr: '   ' }), 'invalid');
  assert.equal(validateVendorEdit({ ...EDIT, nameEn: '' }), 'invalid');
  assert.equal(validateVendorEdit({ ...EDIT, typeCode: '' }), 'invalid');
  assert.equal(
    validateVendorEdit({ ...EDIT, deliveryMode: 'drone' as VendorEdit['deliveryMode'] }),
    'invalid',
  );
});

test('a type the console has never heard of is not refused here: the database decides', () => {
  // the picker reads vendor_types, so a type added there later is a valid choice
  // with no code change; refusing it in the browser would make that impossible
  assert.equal(validateVendorEdit({ ...EDIT, typeCode: 'pharmacy_like' }), null);
});

test('the type reads in the console\u2019s language, and by its code when the table has no name', () => {
  const types = [
    { code: 'restaurant', nameAr: 'مطعم', nameEn: 'Restaurant' },
    { code: 'store', nameAr: 'محل', nameEn: 'Store' },
  ];
  assert.equal(typeLabel(types, 'restaurant', 'en'), 'Restaurant');
  assert.equal(typeLabel(types, 'restaurant', 'ar'), 'مطعم');
  // a type retired since the shop was created still has to read as something
  assert.equal(typeLabel(types, 'pharmacy_like', 'en'), 'pharmacy_like');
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
    phones: [],
    autoConfirm: true,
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
    autoConfirm: vendor.autoConfirm,
  });
  // the slug is not part of an edit: it is the address the shop is known by
  assert.equal('slug' in editOf(vendor), false);
  // the auto-confirm flag is part of it, and starts as the shop has it (0316)
  assert.equal(editOf(vendor).autoConfirm, true);
});

test('the database refusals map to the sentence the screen shows', () => {
  assert.equal(vendorFailureFor({ code: '42501' }), 'notAllowed');
  assert.equal(vendorFailureFor({ message: 'vendor:not_found' }), 'notFound');
  assert.equal(vendorFailureFor({ message: 'vendor:bad_type' }), 'invalid');
  assert.equal(vendorFailureFor({ message: 'vendor:bad_delivery_mode' }), 'invalid');
  assert.equal(vendorFailureFor({ message: 'vendor:name_needs_ar_and_en' }), 'invalid');
  assert.equal(vendorFailureFor({ message: 'boom' }), 'failed');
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

test('a demo build offers the types vendor_types holds', async () => {
  const types = await demo.types();
  // 0341 adds the pharmacy, between market and supermarket, which is the order
  // the migration gives the table. The demo list has to carry it too: a kind a
  // demo build cannot offer is a kind Ali cannot look at before the database
  // has it.
  assert.deepEqual(
    types.map((type) => type.code),
    ['restaurant', 'market', 'pharmacy', 'supermarket', 'store'],
  );
  assert.equal(types[0]?.nameAr, 'مطعم');
  assert.equal(types[0]?.nameEn, 'Restaurant');
});
