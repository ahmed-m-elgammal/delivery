// The two screens the shop's login lives on, rendered with the real
// dictionaries: the add-vendor sheet's preview, and the manage sheet for a shop
// that has no owner. What is enforced here is what a reader sees, not a
// function's return value.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { AdminVendorsState } from '../src/features/admin-vendors/presentation/useAdminVendors.ts';
import type { AdminVendor } from '../src/features/admin-vendors/domain/vendors.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { VendorCreateForm } = await import(
  '../src/features/admin-vendors/presentation/components/VendorCreateForm.tsx'
);
const { VendorManage } = await import(
  '../src/features/admin-vendors/presentation/components/VendorManage.tsx'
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
  types: [],
  assignOwner: async () => false,
};

const VENDOR: AdminVendor = {
  id: 'v1',
  slug: 'pizza-corner',
  nameAr: 'بيتزا كورنر',
  nameEn: 'Pizza Corner',
  typeCode: 'restaurant',
  status: 'draft',
  deliveryMode: 'platform_riders',
  autoConfirm: false,
  isBusy: false,
  phones: [],
  branchCount: 1,
  staffCount: 0,
  ordersToday: 0,
  ordersTodayCancelled: 0,
};

test('the add form shows the address, the password and a way to copy each', () => {
  const text = renderScreen(createElement(VendorCreateForm, { state: STATE }), 'en');
  assert.match(text, /Login address/);
  assert.match(text, /vendor@marketak\.internal/);
  assert.match(text, /Password/);
  assert.match(text, /Copy/);
  assert.match(text, /New password/);
});

test('and the same in Arabic', () => {
  const text = renderScreen(createElement(VendorCreateForm, { state: STATE }), 'ar');
  assert.match(text, /عنوان الدخول/);
  assert.match(text, /كلمة المرور/);
  assert.match(text, /نسخ/);
  assert.match(text, /كلمة مرور جديدة/);
});

test('a shop with no owner is offered its login in the manage sheet', () => {
  const text = renderScreen(createElement(VendorManage, {
    vendor: VENDOR,
    state: STATE,
    onClose: () => {},
    onEdit: () => {},
    onReset: () => {},
  }), 'en');
  assert.match(text, /pizza_corner@marketak\.internal/);
  assert.match(text, /Make its login/);
  assert.match(text, /Copy/);
});

test('and the same in Arabic', () => {
  const text = renderScreen(createElement(VendorManage, {
    vendor: VENDOR,
    state: STATE,
    onClose: () => {},
    onEdit: () => {},
    onReset: () => {},
  }), 'ar');
  assert.match(text, /pizza_corner@marketak\.internal/);
  assert.match(text, /اعمل حسابه/);
  assert.match(text, /نسخ/);
});

test('a shop that already has an owner is not offered a second login', () => {
  const text = renderScreen(
    createElement(VendorManage, {
      vendor: { ...VENDOR, staffCount: 1 },
      state: STATE,
      onClose: () => {},
      onEdit: () => {},
      onReset: () => {},
    }),
    'en',
  );
  assert.doesNotMatch(text, /Make its login/);
  assert.doesNotMatch(text, /pizza_corner@marketak\.internal/);
});
