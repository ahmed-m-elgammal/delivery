import assert from 'node:assert/strict';
import { test } from 'node:test';
import { identityFromName } from '../src/features/admin-shell/domain/admin-identity.ts';

test('the header identity comes from the display name', () => {
  const id = identityFromName('  Mona Said ');
  assert.equal(id?.nameEn, 'Mona Said');
  assert.equal(id?.initialEn, 'M');
  assert.equal(identityFromName('منى')?.initialAr, 'منى'.charAt(0));
});

test('a blank or missing name gives no identity', () => {
  assert.equal(identityFromName(null), null);
  assert.equal(identityFromName('   '), null);
});
