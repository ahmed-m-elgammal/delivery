// The reset of a shop owner's password, without a browser: what the function's
// answers mean, and what the flow hands the screen. The screen test beside this
// one reads the same refusals as sentences in both languages.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  parseVendorReset,
  resetFailureKey,
  VendorResetError,
  vendorResetFailureFrom,
  type VendorResetFailure,
} from '../src/features/admin-vendors/domain/vendor-reset.ts';
import {
  readShopOwnerLogin,
  resetShopOwnerPassword,
} from '../src/features/admin-vendors/presentation/reset-flow.ts';

test('the function’s refusals are read one by one, never all as one failure', () => {
  assert.equal(vendorResetFailureFrom(401, 'missing_session'), 'sessionExpired');
  assert.equal(vendorResetFailureFrom(401, 'bad_session'), 'sessionExpired');
  assert.equal(vendorResetFailureFrom(403, 'not_admin'), 'notAllowed');
  assert.equal(vendorResetFailureFrom(400, 'bad_password'), 'badPassword');
  assert.equal(vendorResetFailureFrom(409, 'no_owner_login'), 'noOwnerLogin');
  assert.equal(vendorResetFailureFrom(409, 'login_gone'), 'loginGone');
  assert.equal(vendorResetFailureFrom(404, 'vendor_not_found'), 'noVendor');
  assert.equal(vendorResetFailureFrom(502, 'reset_failed'), 'failed');
  assert.equal(vendorResetFailureFrom(502, 'audit_failed'), 'auditFailed');
});

test('a function that is not deployed is said out loud, not shown as a plain failure', () => {
  // the gateway answers 404 when the function is not on the project at all
  assert.equal(vendorResetFailureFrom(404, 'not_found'), 'notDeployed');
  assert.equal(vendorResetFailureFrom(404, ''), 'notDeployed');
});

test('anything unrecognised is the plain failure, and a 500 is never a refusal', () => {
  assert.equal(vendorResetFailureFrom(500, ''), 'failed');
  assert.equal(vendorResetFailureFrom(0, ''), 'failed');
  assert.equal(vendorResetFailureFrom(502, 'auth_unreachable'), 'failed');
  assert.equal(vendorResetFailureFrom(400, 'bad_body'), 'failed');
  assert.equal(vendorResetFailureFrom(409, 'something_new'), 'failed');
});

test('the audit failure is its own sentence: the password did change', () => {
  // the one failure where the admin must not read "nothing happened"
  assert.equal(vendorResetFailureFrom(502, 'audit_failed'), 'auditFailed');
  assert.notEqual(vendorResetFailureFrom(502, 'audit_failed'), vendorResetFailureFrom(502, 'reset_failed'));
});

test('the answer carries the owner address, and a missing one is null rather than empty text', () => {
  assert.deepEqual(parseVendorReset({ status: 'reset', email: 'rokna@marketak.internal' }), {
    status: 'reset',
    email: 'rokna@marketak.internal',
  });
  assert.deepEqual(parseVendorReset({ status: 'reset', email: '   ' }), {
    status: 'reset',
    email: null,
  });
  assert.deepEqual(parseVendorReset({ status: 'owner', email: 'rokna@marketak.internal' }), {
    status: 'owner',
    email: 'rokna@marketak.internal',
  });
  // an answer that says neither is not taken for either
  assert.deepEqual(parseVendorReset({ status: 'reset' }), { status: 'reset', email: null });
  assert.deepEqual(parseVendorReset(null), { status: 'unknown', email: null });
});

test('every failure reads as a key of its own', () => {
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
  const keys = failures.map(resetFailureKey);
  assert.deepEqual([...new Set(keys)].length, failures.length);
  for (const failure of failures) {
    assert.equal(resetFailureKey(failure), `admin.vendors.reset.failure.${failure}`);
  }
});

test('a reset that went through hands the screen the address and the done stage', async () => {
  const outcome = await resetShopOwnerPassword(
    {
      resetOwnerPassword: async () => ({ status: 'reset', email: 'rokna@marketak.internal' }),
      ownerLogin: async () => ({ status: 'owner', email: null }),
    },
    'v1',
    'Kx7mQp2rTv9wZd4n',
  );
  assert.deepEqual(outcome, { stage: 'done', email: 'rokna@marketak.internal' });
});

test('a refusal reaches the screen as its own code, not as a thrown error', async () => {
  const outcome = await resetShopOwnerPassword(
    {
      resetOwnerPassword: async () => {
        throw new VendorResetError('noOwnerLogin');
      },
      ownerLogin: async () => ({ status: 'owner', email: null }),
    },
    'v1',
    'Kx7mQp2rTv9wZd4n',
  );
  assert.deepEqual(outcome, { stage: 'failed', failure: 'noOwnerLogin' });
});

test('an error that is not the function’s own is still a failure the screen can word', async () => {
  const outcome = await resetShopOwnerPassword(
    {
      resetOwnerPassword: async () => {
        throw new Error('network down');
      },
      ownerLogin: async () => ({ status: 'owner', email: null }),
    },
    'v1',
    'Kx7mQp2rTv9wZd4n',
  );
  assert.deepEqual(outcome, { stage: 'failed', failure: 'failed' });
});

test('a read that never answered is readFailed, not a failed reset', async () => {
  const outcome = await readShopOwnerLogin(
    {
      resetOwnerPassword: async () => ({ status: 'reset', email: null }),
      ownerLogin: async () => {
        throw new Error('network down');
      },
    },
    'v1',
  );
  assert.deepEqual(outcome, { stage: 'failed', failure: 'readFailed' });
});

test('a read that answered hands back the address', async () => {
  const outcome = await readShopOwnerLogin(
    {
      resetOwnerPassword: async () => ({ status: 'reset', email: null }),
      ownerLogin: async () => ({ status: 'owner', email: 'rokna@marketak.internal' }),
    },
    'v1',
  );
  assert.deepEqual(outcome, { stage: 'done', email: 'rokna@marketak.internal' });
});

test('the password is passed straight through and is not kept by the flow', async () => {
  const seen: string[] = [];
  await resetShopOwnerPassword(
    {
      resetOwnerPassword: async (_vendorId, password) => {
        seen.push(password);
        return { status: 'reset', email: null };
      },
      ownerLogin: async () => ({ status: 'owner', email: null }),
    },
    'v1',
    'Kx7mQp2rTv9wZd4n',
  );
  assert.deepEqual(seen, ['Kx7mQp2rTv9wZd4n']);
});
