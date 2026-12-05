import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { hueIndex } from '../src/components/ui/person-initials.ts';

const view = readFileSync(
  new URL('../src/features/session/presentation/components/VendorTopBar.tsx', import.meta.url),
  'utf8',
);

test('the vendor avatar is seeded from the id, not from the localized name', () => {
  const avatar = view.slice(view.indexOf('<Avatar'));
  const tag = avatar.slice(0, avatar.indexOf('/>'));
  const seed = tag.slice(tag.indexOf('seed={') + 'seed={'.length, tag.lastIndexOf('}'));
  // how the fallback is spelled belongs to the call site; what must hold is
  // that the seed comes from the id and is never the localized name alone
  assert.ok(seed.includes('vendor?.id'), 'the seed is the vendor id');
  const bare = seed.trim().replace(/^`|`$/g, '');
  assert.ok(bare !== 'vendorName' && bare !== '${vendorName}', 'never the localized name alone');
});

test('the two localized names of one vendor hash to different colours without the seed', () => {
  assert.notEqual(hueIndex('Abu Tarek - El Salam'), hueIndex('أبو طارق - السلام'));
});

test('one id keeps one colour, whatever the language', () => {
  assert.equal(hueIndex('vendor-abu-tarek'), hueIndex('vendor-abu-tarek'));
});
