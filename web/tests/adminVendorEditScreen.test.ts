// The edit sheet, rendered with the real dictionaries in both languages: what a
// reader sees, not what a function returns. The fields, the type names the
// database holds, the slug it says is fixed, a shop whose type the picker does
// not list, and the sheet in a refused state - the last one rendered from a
// refusal rather than only read in the dictionary.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { AdminVendorsState } from '../src/features/admin-vendors/presentation/useAdminVendors.ts';
import type { AdminVendor } from '../src/features/admin-vendors/domain/vendors.ts';
import { editFailureKey } from '../src/features/admin-vendors/domain/vendors.ts';
import { enAdmin } from '../src/i18n/en-admin.ts';
import { arAdmin } from '../src/i18n/ar-admin.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { VendorEditForm } = await import(
  '../src/features/admin-vendors/presentation/components/VendorEditForm.tsx'
);

const STATE: AdminVendorsState = {
  status: 'ready',
  stale: false,
  vendors: [],
  visible: [],
  counts: { all: 0, active: 0, draft: 0, suspended: 0 },
  statusFilter: 'all',
  query: '',
  setStatusFilter: () => {},
  setQuery: () => {},
  reload: () => {},
  failure: null,
  working: false,
  create: async () => ({ stage: 'vendor', failure: 'failed' }),
  createLogin: async () => ({ stage: 'login', vendorId: 'v1', failure: 'failed', keptEmail: null }),
  setVendorStatus: async () => {},
  resetOwnerPassword: async () => ({ stage: 'failed', failure: 'failed' }),
  ownerLogin: async () => ({ stage: 'done', email: 'el_nour@marketak.internal' }),
  editVendor: async () => null,
  types: [
    { code: 'restaurant', nameAr: 'مطعم', nameEn: 'Restaurant' },
    { code: 'supermarket', nameAr: 'سوبر ماركت', nameEn: 'Supermarket' },
  ],
  assignOwner: async () => false,
};

const VENDOR: AdminVendor = {
  id: 'v1',
  slug: 'el-nour',
  nameAr: 'سوبر ماركت النور',
  nameEn: 'El Nour Supermarket',
  typeCode: 'supermarket',
  status: 'active',
  deliveryMode: 'platform_riders',
  isBusy: false,
  phones: [],
  autoConfirm: false,
  branchCount: 1,
  staffCount: 1,
  ordersToday: 0,
  ordersTodayCancelled: 0,
};

const render = (
  locale: 'en' | 'ar',
  vendor: AdminVendor = VENDOR,
  state = STATE,
  initialFailure: 'notFound' | 'invalid' | null = null,
) =>
  renderScreen(
    createElement(VendorEditForm, { vendor, state, onClose: () => {}, initialFailure }),
    locale,
  );

test('the edit sheet shows the four fields, in English', () => {
  const text = render('en');
  assert.match(text, /Name in Arabic/);
  assert.match(text, /Name in English/);
  assert.match(text, /Type/);
  assert.match(text, /Delivery/);
  assert.match(text, /Save the changes/);
  assert.match(text, /Cancel/);
});

test('the edit sheet says the short name is fixed, and shows it', () => {
  const en = render('en');
  assert.match(en, /el-nour/);
  assert.match(en, /The short name is fixed/);
  const ar = render('ar');
  assert.match(ar, /el-nour/);
  assert.match(ar, /الاسم القصير ثابت/);
});

test('the edit sheet shows the type names the database holds, not codes', () => {
  const en = render('en');
  assert.match(en, /Supermarket/);
  assert.doesNotMatch(en, /platform_riders/);
  const ar = render('ar');
  assert.match(ar, /سوبر ماركت/);
});

test('the edit sheet reads in Arabic, with its own buttons', () => {
  const text = render('ar');
  assert.match(text, /الاسم بالعربي/);
  assert.match(text, /الاسم بالإنجليزي/);
  assert.match(text, /النوع/);
  assert.match(text, /التوصيل/);
  assert.match(text, /احفظ التعديل/);
  assert.match(text, /إلغاء/);
});

test('the sheet renders the refusal the database answered, in English', () => {
  const text = render('en', VENDOR, STATE, 'notFound');
  assert.match(text, /That shop is gone\. Reload the screen\./);
  assert.doesNotMatch(text, /The change did not save/);
});

test('the sheet renders the refusal the database answered, in Arabic', () => {
  const text = render('ar', VENDOR, STATE, 'notFound');
  assert.match(text, /المحل ده مش موجود/);
});

test('an invalid save is worded as its own sentence, not as the generic one', () => {
  const text = render('en', VENDOR, STATE, 'invalid');
  assert.match(text, /Check the names and the short name/);
});

test('every refusal the sheet can show has its own sentence, in both languages', () => {
  // the sheet words the failure the call answered with, so this is the list of
  // sentences it can reach: none of them is the generic one by accident
  for (const failure of ['notFound', 'invalid', 'notAllowed', 'failed'] as const) {
    const key = editFailureKey(failure);
    assert.equal(key, `admin.vendors.failure.${failure}`);
    assert.ok((enAdmin[key] ?? '').trim() !== '', `en is missing ${key}`);
    assert.ok((arAdmin[key] ?? '').trim() !== '', `ar is missing ${key}`);
  }
  assert.match(enAdmin[editFailureKey('notFound')] ?? '', /gone/);
  assert.match(arAdmin[editFailureKey('notFound')] ?? '', /مش موجود/);
});

test('a shop whose type the picker does not list keeps its own type as a choice', () => {
  // a type retired since the shop was created: opening the sheet must not
  // silently change what the shop is
  const text = render('en', { ...VENDOR, typeCode: 'pharmacy_like' });
  assert.match(text, /pharmacy_like/);
});
