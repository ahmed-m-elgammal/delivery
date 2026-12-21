import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminRider } from '../src/features/admin-riders/domain/riders.ts';
import {
  accountsOwing,
  riderHintKey,
  stoppedRiders,
} from '../src/features/admin-riders/presentation/plain-riders.ts';

function rider(id: string, over: Partial<AdminRider> = {}): AdminRider {
  return {
    userId: id,
    name: `name-${id}`,
    email: `${id}@example.test`,
    phone: '',
    status: 'approved',
    vendorId: null,
    vendorNameAr: '',
    vendorNameEn: '',
    isOnline: false,
    owesPiasters: 0,
    ...over,
  };
}

test('rejected and revoked both count as not riding', () => {
  assert.equal(stoppedRiders({ all: 4, requested: 0, approved: 1, rejected: 1, revoked: 2 }), 3);
});

test('each status gets a plain line, online and offline told apart', () => {
  assert.equal(riderHintKey(rider('a', { isOnline: true })), 'admin.plain.riders.hint.online');
  assert.equal(riderHintKey(rider('b')), 'admin.plain.riders.hint.offline');
  assert.equal(riderHintKey(rider('c', { status: 'requested' })), 'admin.plain.riders.hint.requested');
  assert.equal(riderHintKey(rider('d', { status: 'rejected' })), 'admin.plain.riders.hint.rejected');
  assert.equal(riderHintKey(rider('e', { status: 'revoked' })), 'admin.plain.riders.hint.revoked');
});

test('a rider who was stopped is not called online', () => {
  assert.equal(
    riderHintKey(rider('f', { status: 'revoked', isOnline: true })),
    'admin.plain.riders.hint.revoked',
  );
});

test('the largest debts come first and accounts that owe nothing are left out', () => {
  const account = (id: string, balancePiasters: number) => ({
    accountId: id,
    nameAr: id,
    nameEn: `name-${id}`,
    balancePiasters,
    lastSettledAt: null,
  });
  const rows = accountsOwing(
    [account('a', 500), account('b', 9_000), account('c', 0), account('d', -7_500)],
    (row) => row.nameEn,
  );
  assert.deepEqual(rows.map((row) => row.id), ['b', 'a']);
  assert.equal(rows[0]?.value, 9_000);
});
