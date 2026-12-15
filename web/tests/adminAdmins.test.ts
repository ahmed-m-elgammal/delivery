import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  adminsFailureFor,
  inviteFailureFrom,
  invitePending,
  looksLikeEmail,
  parseAdminRow,
  validateInvite,
} from '../src/features/admin-admins/domain/admins.ts';

test('an address needs an @ with something on both sides', () => {
  assert.equal(looksLikeEmail('a@b.co'), true);
  assert.equal(looksLikeEmail('  a@b.co  '), true);
  assert.equal(looksLikeEmail('a@b'), false);
  assert.equal(looksLikeEmail('@b.co'), false);
  assert.equal(looksLikeEmail('a b@c.co'), false);
  assert.equal(validateInvite(''), 'badEmail');
  assert.equal(validateInvite('a@b.co'), null);
});

test('any domain is fine: the rule is not a domain rule', () => {
  for (const address of ['someone@gmail.com', 'owner@shop.eg', 'x@y.example']) {
    assert.equal(validateInvite(address), null, address);
  }
});

test("the invite function's answers become the sentences the screen shows", () => {
  assert.equal(inviteFailureFrom(403, { error: 'not_admin' }), 'notAllowed');
  // a session that ended is its own sentence: asking for permission is the wrong advice
  assert.equal(inviteFailureFrom(401, { error: 'bad_session' }), 'sessionExpired');
  assert.equal(inviteFailureFrom(409, { error: 'changed' }), 'changed');
  assert.equal(inviteFailureFrom(400, { error: 'bad_email' }), 'badEmail');
  assert.equal(inviteFailureFrom(409, { error: 'no_login' }), 'noLogin');
  assert.equal(inviteFailureFrom(502, { error: 'invite_failed' }), 'inviteFailed');
  assert.equal(inviteFailureFrom(502, { error: 'grant_failed' }), 'grantFailed');
  // the project's own mailer has answers of its own, and they are not "try again"
  assert.equal(inviteFailureFrom(429, { error: 'invite_rate_limited' }), 'rateLimited');
  assert.equal(inviteFailureFrom(422, { error: 'invite_address_not_authorized' }), 'addressNotAuthorized');
  // anything unread is a plain failure, never a quiet success
  assert.equal(inviteFailureFrom(500, {}), 'failed');
});

test("the database's refusal on the list is not allowed, and anything else is a failure", () => {
  assert.equal(adminsFailureFor({ code: '42501' }), 'notAllowed');
  assert.equal(adminsFailureFor({ code: 'PGRST301', message: 'jwt expired' }), 'failed');
  assert.equal(adminsFailureFor({ message: 'boom' }), 'failed');
});

test('a list row becomes an admin, and a missing name or address stays null', () => {
  const admin = parseAdminRow({
    user_id: 'u1',
    email: 'ops@marketak.test',
    display_name: 'Ops',
    status: 'approved',
    requested_at: '2026-12-10T11:30:00.000Z',
    decided_at: '2026-12-10T11:30:00.000Z',
  });
  assert.equal(admin.userId, 'u1');
  assert.equal(admin.displayName, 'Ops');
  assert.equal(admin.status, 'approved');
  assert.equal(admin.decidedAt, '2026-12-10T11:30:00.000Z');

  const bare = parseAdminRow({ user_id: 'u2', email: '  ', display_name: null, status: 'revoked' });
  assert.equal(bare.email, null);
  assert.equal(bare.displayName, null);
  assert.equal(bare.status, 'revoked');
  assert.equal(bare.decidedAt, null);
});

test('a status the screen does not know never reads as approved', () => {
  assert.equal(parseAdminRow({ user_id: 'u3', status: 'something_new' }).status, 'requested');
});

test('an approved admin who has never signed in is a pending invite', () => {
  const pending = parseAdminRow({
    user_id: 'u4',
    status: 'approved',
    decided_at: '2026-12-15T09:00:00.000Z',
    last_sign_in_at: null,
  });
  assert.equal(invitePending(pending), true);
  const signedIn = parseAdminRow({
    user_id: 'u5',
    status: 'approved',
    last_sign_in_at: '2026-12-15T10:00:00.000Z',
  });
  assert.equal(invitePending(signedIn), false);
  assert.equal(signedIn.lastSignInAt, '2026-12-15T10:00:00.000Z');
  // a revoked row is not a pending invite either
  assert.equal(invitePending(parseAdminRow({ user_id: 'u6', status: 'revoked' })), false);
});
