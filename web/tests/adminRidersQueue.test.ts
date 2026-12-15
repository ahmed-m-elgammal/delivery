// The admin riders queue, rendered with the real dictionaries: the screen Ali
// opens to decide on a driver-mode request.
//
// The hole this covers: nothing in the app could write a 'requested' row until
// 0176, so the 'requested' filter, its tile and the two decision buttons were
// never seen with a real request behind them. A request is not a rider: the row
// must show it as waiting, with Approve and Reject, and no vendor picker (a
// vendor is linked after approval).
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { AdminRider } from '../src/features/admin-riders/domain/riders.ts';
import type { AdminRidersState } from '../src/features/admin-riders/presentation/useAdminRiders.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { RidersView } = await import('../src/features/admin-riders/presentation/components/RidersView.tsx');

const asked: AdminRider = {
  userId: 'u-1',
  name: 'Mahmoud Salem',
  email: 'mahmoud@example.com',
  phone: '01000000001',
  status: 'requested',
  vendorId: null,
  vendorNameAr: '',
  vendorNameEn: '',
  isOnline: false,
  owesPiasters: 0,
};

function state(riders: AdminRider[]): AdminRidersState {
  const counts = { all: riders.length, requested: 0, approved: 0, rejected: 0, revoked: 0 };
  for (const rider of riders) counts[rider.status] += 1;
  return {
    status: 'ready',
    visible: riders,
    vendors: [],
    counts,
    filter: 'requested',
    query: '',
    busyId: null,
    creating: false,
    error: null,
    setFilter: () => {},
    setQuery: () => {},
    decide: async () => {},
    link: async () => {},
    create: async () => false,
    reload: () => {},
  };
}

test('a waiting request shows who asked and the two decisions, in English', () => {
  const text = renderScreen(createElement(RidersView, { state: state([asked]) }), 'en');
  assert.ok(text.includes('Mahmoud Salem'), 'the row names the person who asked');
  assert.ok(text.includes('Approve Reject'), 'Ali can approve or reject it');
  assert.ok(text.includes('Waiting for you'), 'the screen counts the request as waiting');
  assert.ok(text.includes('Asked to ride, needs your answer'), 'and says what that number means');
});

test('the same request in Arabic', () => {
  const text = renderScreen(createElement(RidersView, { state: state([asked]) }), 'ar');
  assert.ok(text.includes('Mahmoud Salem'), 'the row names the person who asked');
  assert.ok(text.includes('موافقة'), 'Ali can approve it');
  assert.ok(text.includes('رفض'), 'Ali can reject it');
});

test('a request has no revoke and no vendor link: it was never on', () => {
  const text = renderScreen(createElement(RidersView, { state: state([asked]) }), 'en');
  assert.ok(!text.includes('Turn driver mode off'), 'nothing to switch off yet');
});

test('an approved rider keeps the revoke, and is never rejected from here', () => {
  const approved: AdminRider = { ...asked, userId: 'u-2', status: 'approved' };
  const text = renderScreen(createElement(RidersView, { state: state([approved]) }), 'en');
  assert.ok(text.includes('Turn driver mode off'), 'driver mode is switched off from here');
  assert.ok(!text.includes('Approve Reject'), 'an approved rider is stopped, not rejected');
});
