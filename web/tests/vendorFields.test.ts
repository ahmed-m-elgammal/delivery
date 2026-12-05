import assert from 'node:assert/strict';
import { test } from 'node:test';
import { missingVendorFields, type NewVendor } from '../src/features/admin-vendors/domain/vendors.ts';

const DRAFT: NewVendor = {
  typeCode: 'restaurant',
  slug: '',
  nameAr: '',
  nameEn: '',
  deliveryMode: 'platform_riders',
};

test('an empty draft is missing all three fields, in form order', () => {
  assert.deepEqual(missingVendorFields(DRAFT), ['nameAr', 'nameEn', 'slug']);
});

test('a filled draft is missing nothing', () => {
  assert.deepEqual(missingVendorFields({ ...DRAFT, nameAr: 'أبو طارق', nameEn: 'Abu Tarek', slug: 'abu-tarek' }), []);
});

test('a malformed slug is flagged on its own', () => {
  assert.deepEqual(missingVendorFields({ ...DRAFT, nameAr: 'أبو طارق', nameEn: 'Abu Tarek', slug: 'Abu Tarek!' }), [
    'slug',
  ]);
});

test('whitespace does not count as a name', () => {
  assert.deepEqual(missingVendorFields({ ...DRAFT, nameAr: '   ', nameEn: 'Abu Tarek', slug: 'abu' }), ['nameAr']);
});
