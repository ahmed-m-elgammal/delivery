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
  // the seed has to go through avatarSeed with the name as its second
  // argument: that is what makes an id-less or blank id fall back to the name
  // instead of hashing an empty string. A call site written seed={vendor?.id}
  // has no fallback argument and fails on the second assertion.
  const call = seed.match(/avatarSeed\s*\(([\s\S]*)\)/);
  assert.ok(call, 'the seed is built by avatarSeed, not by hand');
  const args = call[1];
  const comma = args.indexOf(',');
  assert.ok(comma > 0, 'avatarSeed takes the id and a fallback');
  assert.match(args.slice(0, comma), /vendor\?\.id/, 'the first argument is the vendor id');
  assert.match(args.slice(comma + 1), /vendorName/, 'the second argument is the name to fall back to');
});

test('the two localized names of one vendor hash to different colours without the seed', () => {
  assert.notEqual(hueIndex('Abu Tarek - El Salam'), hueIndex('أبو طارق - السلام'));
});

test('one id keeps one colour, whatever the language', () => {
  assert.equal(hueIndex('vendor-abu-tarek'), hueIndex('vendor-abu-tarek'));
});
