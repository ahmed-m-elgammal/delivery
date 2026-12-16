import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  MAX_CODE_USES,
  codeState,
  createCodeProblem,
  expiryDay,
  expiryFromDays,
  parseRoleCode,
  usesLeft,
  type RoleCode,
  type RoleCodeRow,
} from '../src/features/admin-riders/domain/role-codes.ts';

const NOW = new Date('2026-12-16T10:00:00Z');

const row = (over: Partial<RoleCodeRow> = {}): RoleCodeRow => ({
  id: 'c1',
  code: 'RIDERS2026',
  role: 'rider',
  max_uses: 10,
  used_count: 3,
  expires_at: '2026-12-21T10:00:00+00:00',
  revoked_at: null,
  note: 'Launch riders',
  created_at: '2026-12-14T10:00:00+00:00',
  created_by: 'Ali',
  redemptions: [
    { name: 'Mahmoud', email: 'mahmoud@example.test', redeemed_at: '2026-12-15T09:12:00+00:00' },
  ],
  ...over,
});

const code = (over: Partial<RoleCode> = {}): RoleCode => ({ ...parseRoleCode(row()), ...over });

test('a row becomes a code with its uses and the people who used it', () => {
  const parsed = parseRoleCode(row());
  assert.equal(parsed.code, 'RIDERS2026');
  assert.equal(parsed.maxUses, 10);
  assert.equal(parsed.usedCount, 3);
  assert.equal(parsed.note, 'Launch riders');
  assert.equal(parsed.redemptions.length, 1);
  assert.equal(parsed.redemptions[0]?.email, 'mahmoud@example.test');
});

test('a code with no redemptions and no note is still a code', () => {
  const parsed = parseRoleCode(row({ redemptions: null, note: null, revoked_at: null }));
  assert.deepEqual(parsed.redemptions, []);
  assert.equal(parsed.note, null);
  assert.equal(parsed.revokedAt, null);
});

test('uses left never goes below zero, even on a row the server has not caught up with', () => {
  assert.equal(usesLeft(code()), 7);
  assert.equal(usesLeft(code({ usedCount: 10 })), 0);
  assert.equal(usesLeft(code({ usedCount: 12 })), 0);
});

test('a code is live until it runs out, expires, or is revoked', () => {
  assert.equal(codeState(code(), NOW), null);
  assert.equal(codeState(code({ usedCount: 10 }), NOW), 'used');
  assert.equal(codeState(code({ expiresAt: '2026-12-16T09:59:00Z' }), NOW), 'expired');
  // the moment it expires is not a moment it still works
  assert.equal(codeState(code({ expiresAt: '2026-12-16T10:00:00Z' }), NOW), 'expired');
  assert.equal(codeState(code({ revokedAt: '2026-12-16T09:00:00Z' }), NOW), 'revoked');
  // a revoke is the reason the list names, even when the uses are gone too
  assert.equal(
    codeState(code({ usedCount: 10, revokedAt: '2026-12-16T09:00:00Z' }), NOW),
    'revoked',
  );
});

test('the create form refuses a use count the server would refuse', () => {
  assert.equal(createCodeProblem('10', '7'), null);
  assert.equal(createCodeProblem('1', '1'), null);
  assert.equal(createCodeProblem(String(MAX_CODE_USES), '365'), null);
  assert.equal(createCodeProblem('0', '7'), 'uses');
  assert.equal(createCodeProblem('101', '7'), 'uses');
  assert.equal(createCodeProblem('2.5', '7'), 'uses');
  assert.equal(createCodeProblem('', '7'), 'uses');
  assert.equal(createCodeProblem('ten', '7'), 'uses');
  assert.equal(createCodeProblem('10', '0'), 'days');
  assert.equal(createCodeProblem('10', '-1'), 'days');
  assert.equal(createCodeProblem('10', '366'), 'days');
  assert.equal(createCodeProblem('10', ''), 'days');
});

test('the expiry the form sends is days from now, and the list prints the day', () => {
  assert.equal(expiryFromDays(7, NOW), '2026-12-23T10:00:00.000Z');
  assert.equal(expiryDay(code({ expiresAt: '2026-12-23T10:00:00.000Z' })), '2026-12-23');
});
