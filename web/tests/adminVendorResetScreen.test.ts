// The reset of a shop owner's password, rendered with the real dictionaries in
// both languages: what a reader sees, not what a function returns. The action on
// the Manage sheet, the panel that sets the password, the refused state, and the
// panel that shows the new password once - in English and in Arabic.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { AdminVendorsState } from '../src/features/admin-vendors/presentation/useAdminVendors.ts';
import type { AdminVendor } from '../src/features/admin-vendors/domain/vendors.ts';
import {
  resetFailureKey,
  type VendorResetFailure,
} from '../src/features/admin-vendors/domain/vendor-reset.ts';
import { enVendorReset } from '../src/i18n/en-vendor-reset.ts';
import { arVendorReset } from '../src/i18n/ar-vendor-reset.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { VendorResetPanel } = await import(
  '../src/features/admin-vendors/presentation/components/VendorResetPanel.tsx'
);
const { VendorResetReady } = await import(
  '../src/features/admin-vendors/presentation/components/VendorResetReady.tsx'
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
  resetOwnerPassword: async () => ({ stage: 'failed', failure: 'failed' }),
  ownerLogin: async () => ({ stage: 'done', email: 'el_nour@marketak.internal' }),
  setVendorStatus: async () => {},
  editVendor: async () => null,
  types: [],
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
  autoConfirm: false,
  isBusy: false,
  phones: [],
  branchCount: 1,
  staffCount: 1,
  ordersToday: 0,
  ordersTodayCancelled: 0,
};

const panel = (
  locale: 'en' | 'ar',
  initialFailure: VendorResetFailure | null = null,
  state = STATE,
) =>
  renderScreen(
    createElement(VendorResetPanel, { vendor: VENDOR, state, onClose: () => {}, initialFailure }),
    locale,
  );

test('a shop with an owner login offers the reset on its Manage sheet, in English', () => {
  const text = renderScreen(
    createElement(VendorManage, {
      vendor: VENDOR,
      state: STATE,
      onClose: () => {},
      onEdit: () => {},
      onReset: () => {},
    }),
    'en',
  );
  assert.match(text, /This store already has an owner login/);
  assert.match(text, /Reset owner password/);
});

test('the same action reads in Arabic', () => {
  const text = renderScreen(
    createElement(VendorManage, {
      vendor: VENDOR,
      state: STATE,
      onClose: () => {},
      onEdit: () => {},
      onReset: () => {},
    }),
    'ar',
  );
  assert.match(text, /إعادة تعيين كلمة مرور المالك/);
});

test('a shop with no owner login is offered the login, not a reset', () => {
  // the other half of the same sheet: there is no password to reset yet, and the
  // screen says so by offering the login that has to be made first
  const text = renderScreen(
    createElement(VendorManage, {
      vendor: { ...VENDOR, staffCount: 0 },
      state: STATE,
      onClose: () => {},
      onEdit: () => {},
      onReset: () => {},
    }),
    'en',
  );
  assert.match(text, /Make its login/);
  assert.doesNotMatch(text, /Reset owner password/);
});

test('the reset panel shows the password, the warning and the one button, in English', () => {
  const text = panel('en');
  assert.match(text, /Set a new password for the login this shop runs on/);
  assert.match(text, /Password/);
  assert.match(text, /Copy/);
  assert.match(text, /New password/);
  assert.match(text, /stops working the moment you set the new one/);
  assert.match(text, /Set the new password/);
  assert.match(text, /Cancel/);
  // the warning is the sentence that makes the action safe to press
  assert.match(text, /Nothing else about the shop changes|nothing else about the shop/i);
});

test('the reset panel reads in Arabic, with its own buttons', () => {
  const text = panel('ar');
  assert.match(text, /حدّد كلمة مرور جديدة/);
  assert.match(text, /كلمة المرور/);
  assert.match(text, /نسخ/);
  assert.match(text, /كلمة مرور جديدة/);
  assert.match(text, /حدّد كلمة المرور الجديدة/);
  assert.match(text, /إلغاء/);
});

test('the panel names the login before the button, so the admin knows whose password it is', () => {
  const internal = renderScreen(
    createElement(VendorResetPanel, {
      vendor: VENDOR,
      state: STATE,
      onClose: () => {},
      initialOwner: { email: 'el_nour@marketak.internal' },
    }),
    'en',
  );
  assert.match(internal, /el_nour@marketak\.internal/);
  assert.match(internal, /Login address/);
  // a shop address says nothing more: it is the normal case
  assert.doesNotMatch(internal, /real mailbox/);

  // an owner on a real mailbox is a person's own account, and the panel says so
  const real = renderScreen(
    createElement(VendorResetPanel, {
      vendor: VENDOR,
      state: STATE,
      onClose: () => {},
      initialOwner: { email: 'owner@gmail.example' },
    }),
    'en',
  );
  assert.match(real, /owner@gmail\.example/);
  assert.match(real, /real mailbox, not on marketak\.internal/);
});

test('a login that could not be read says so without pretending a reset was tried', () => {
  // the read happens when the sheet opens, and a static render does not run it,
  // so what is asserted here is the sentence the panel words it with
  const en = enVendorReset[resetFailureKey('readFailed')] ?? '';
  const ar = arVendorReset[resetFailureKey('readFailed')] ?? '';
  assert.match(en, /could not be read/);
  assert.doesNotMatch(en, /The password was not changed/);
  assert.ok(ar.trim() !== '');
});

test('a shop with no owner login is offered no confirm button at all', () => {
  const text = panel('en', 'noOwnerLogin');
  assert.doesNotMatch(text, /Set the new password/);
});

test('a shop with no owner login is worded plainly in the panel, in both languages', () => {
  assert.match(panel('en', 'noOwnerLogin'), /This shop has no owner login yet\. Make its login first/);
  assert.match(panel('ar', 'noOwnerLogin'), /ملوش حساب مالك لسه/);
});

test('a password that did change but was not recorded is not worded as a failure', () => {
  const text = panel('en', 'auditFailed');
  assert.match(text, /The password was changed, but the audit trail did not record it/);
  assert.doesNotMatch(text, /The password was not changed/);
  assert.match(panel('ar', 'auditFailed'), /اتغيرت/);
});

test('the panel after the reset shows the login, the password once and a copy for each', () => {
  const en = renderScreen(
    createElement(VendorResetReady, {
      email: 'el_nour@marketak.internal',
      password: 'Kx7mQp2rTv9wZd4n',
      onClose: () => {},
    }),
    'en',
  );
  assert.match(en, /The new password is set/);
  assert.match(en, /el_nour@marketak\.internal/);
  assert.match(en, /Kx7mQp2rTv9wZd4n/);
  assert.match(en, /Login address/);
  assert.match(en, /this panel is the last place it is shown/);
  assert.match(en, /Close/);
  assert.equal((en.match(/Copy/g) ?? []).length >= 2, true, 'both values have a copy button');

  const ar = renderScreen(
    createElement(VendorResetReady, {
      email: 'el_nour@marketak.internal',
      password: 'Kx7mQp2rTv9wZd4n',
      onClose: () => {},
    }),
    'ar',
  );
  assert.match(ar, /كلمة المرور الجديدة اتحددت/);
  assert.match(ar, /el_nour@marketak\.internal/);
  assert.match(ar, /Kx7mQp2rTv9wZd4n/);
  assert.match(ar, /عنوان الدخول/);
  assert.match(ar, /آخر مكان بتظهر فيه/);
  assert.match(ar, /إغلاق/);
});

test('a login with no address on file still shows the password, without an empty row', () => {
  const text = renderScreen(
    createElement(VendorResetReady, { email: null, password: 'Kx7mQp2rTv9wZd4n', onClose: () => {} }),
    'en',
  );
  assert.match(text, /The new password for this shop login is below/);
  assert.doesNotMatch(text, /Login address/);
  assert.match(text, /Kx7mQp2rTv9wZd4n/);
});

test('every refusal the panel can show has its own sentence, in both languages', () => {
  // the panel words the failure the call answered with, so this is the list of
  // sentences it can reach: none of them is the generic one by accident
  const failures: VendorResetFailure[] = [
    'readFailed',
    'notAllowed',
    'sessionExpired',
    'noOwnerLogin',
    'loginGone',
    'noVendor',
    'badPassword',
    'auditFailed',
    'notDeployed',
    'failed',
  ];
  const seen = new Set<string>();
  for (const failure of failures) {
    const key = resetFailureKey(failure);
    const en = (enVendorReset[key] ?? '').trim();
    const ar = (arVendorReset[key] ?? '').trim();
    assert.ok(en !== '', `en is missing ${key}`);
    assert.ok(ar !== '', `ar is missing ${key}`);
    seen.add(en);
    seen.add(ar);
  }
  // two failures that read the same are one sentence pretending to be two
  assert.equal(seen.size, failures.length * 2);
  assert.match(enVendorReset[resetFailureKey('noOwnerLogin')] ?? '', /no owner login/);
  assert.match(arVendorReset[resetFailureKey('noOwnerLogin')] ?? '', /مالك/);
});
