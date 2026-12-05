import assert from 'node:assert/strict';
import { test } from 'node:test';
import { identityFromName } from '../src/features/admin-shell/domain/admin-identity.ts';

test('the header identity comes from the display name', () => {
  const id = identityFromName('  Mona Said ', 'user-1');
  assert.equal(id?.nameEn, 'Mona Said');
  assert.equal(id?.initialEn, 'M');
  assert.equal(identityFromName('منى', 'user-1')?.initialAr, 'منى'.charAt(0));
});

test('the identity carries the users row id, so the avatar can keep its colour', () => {
  assert.equal(identityFromName('Mona Said', 'user-1')?.id, 'user-1');
});

test('a blank or missing name gives no identity', () => {
  assert.equal(identityFromName(null, 'user-1'), null);
  assert.equal(identityFromName('   ', 'user-1'), null);
});
