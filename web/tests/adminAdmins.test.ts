import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  adminsFailureFor,
  inviteFailureFrom,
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
  assert.equal(inviteFailureFrom(401, { error: 'bad_session' }), 'notAllowed');
  assert.equal(inviteFailureFrom(400, { error: 'bad_email' }), 'badEmail');
  assert.equal(inviteFailureFrom(409, { error: 'no_login' }), 'noLogin');
  assert.equal(inviteFailureFrom(502, { error: 'invite_failed' }), 'inviteFailed');
  assert.equal(inviteFailureFrom(502, { error: 'grant_failed' }), 'grantFailed');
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

test('a status the screen does not know reads as approved, never as blank', () => {
  assert.equal(parseAdminRow({ user_id: 'u3', status: 'something_new' }).status, 'approved');
});
