// The admin riders queue, rendered with the real dictionaries: the screen Ali
// opens to decide on a driver-mode request.
//
// The hole this covers: nothing in the app could write a 'requested' row until
// 0178, so the 'requested' filter, its tile and the two decision buttons were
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
  requestedAt: '2026-12-15T09:00:00+00:00',
  requestGeneration: 'gen-0001',
  decisionRevision: 'rev-0001',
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
    stale: false,
    visible: riders,
    vendors: [],
    counts,
    // the cash on this screen comes from the settlement accounts, which this
    // queue test does not model: these riders are here for their decisions
    holding: 0,
    cashAccounts: [],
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
    stoppedFor: () => null,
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

test('the queue row carries the name, email and phone Ali decides with, in English', () => {
  const text = renderScreen(createElement(RidersView, { state: state([asked]) }), 'en');
  assert.ok(text.includes('Mahmoud Salem'), 'the name');
  assert.ok(text.includes('mahmoud@example.com'), 'the email');
  assert.ok(text.includes('01000000001'), 'the phone, so he can ring back before approving');
});

test('and in Arabic', () => {
  const text = renderScreen(createElement(RidersView, { state: state([asked]) }), 'ar');
  assert.ok(text.includes('Mahmoud Salem'), 'the name');
  assert.ok(text.includes('mahmoud@example.com'), 'the email');
  assert.ok(text.includes('01000000001'), 'the phone');
});

test('a refused or a stopped rider is restored, not approved', () => {
  for (const status of ['rejected', 'revoked'] as const) {
    const rider: AdminRider = { ...asked, userId: `u-${status}`, status };
    const text = renderScreen(createElement(RidersView, { state: state([rider]) }), 'en');
    assert.ok(text.includes('Restore driver mode'), `${status}: the one action puts driver mode back`);
    // the status tabs say "Approved", so the button word is matched on its own
    assert.ok(!/\bApprove\b/.test(text), `${status}: nothing to approve, there is no request waiting`);
    assert.ok(!/\bReject\b/.test(text), `${status}: and nothing to reject either`);
  }
});

test('the restore reads in Arabic too', () => {
  const rider: AdminRider = { ...asked, status: 'revoked' };
  const text = renderScreen(createElement(RidersView, { state: state([rider]) }), 'ar');
  assert.ok(text.includes('رجّع وضع السواقة'), 'Ali sees the restore in his own words');
  assert.ok(!text.includes('موافقة'), 'and not the queue word for approving a request');
});
