import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { avatarHueIndex } from '../src/components/ui/person-initials.ts';
import {
  adminAvatarProps,
  identityFromName,
  type AdminIdentity,
} from '../src/features/admin-shell/domain/admin-identity.ts';

const aliMax: AdminIdentity = {
  id: 'user-1',
  nameAr: 'علي ماكس',
  nameEn: 'Ali Max',
  initialAr: 'ع',
  initialEn: 'A',
};

const monaSaid: AdminIdentity = { ...aliMax, id: 'user-2', nameAr: 'منى سعيد', nameEn: 'Mona Said' };

test('one admin keeps one avatar colour, in Arabic and in English', () => {
  const ar = adminAvatarProps(aliMax, 'ar');
  const en = adminAvatarProps(aliMax, 'en');
  assert.equal(ar.seed, en.seed, 'the seed is the id, so it cannot move with the language');
  assert.equal(avatarHueIndex(ar.seed, ar.label), avatarHueIndex(en.seed, en.label));
});

test('the name alone would give that admin two colours, which is the bug', () => {
  assert.notEqual(avatarHueIndex(undefined, 'علي ماكس'), avatarHueIndex(undefined, 'Ali Max'));
});

test('two admins do not share a colour', () => {
  const hues = [aliMax, monaSaid, { ...aliMax, id: 'user-3' }, { ...aliMax, id: 'user-4' }].map((identity) =>
    avatarHueIndex(adminAvatarProps(identity, 'en').seed, identity.nameEn),
  );
  assert.ok(new Set(hues).size > 1, 'four ids must not all land on one hue');
});

test('the identity built from the users row carries the id the seed needs', () => {
  const identity = identityFromName('Mona Said', 'user-2');
  assert.equal(identity?.id, 'user-2');
  assert.equal(adminAvatarProps(identity!, 'en').seed, 'user-2');
});

test('the admin header draws the avatar from that function, not from hand-built props', () => {
  const bar = readFileSync(
    new URL('../src/features/admin-shell/presentation/components/AdminTopBar.tsx', import.meta.url),
    'utf8',
  );
  // the header has to spread the props the function builds; how the tag is
  // spelled, wrapped or extended is not what this holds
  assert.match(
    bar,
    /<Avatar\b[^>]*\{\.\.\.adminAvatarProps\(\s*session\.admin\s*,\s*locale\s*\)\s*\}/,
    'the header draws its avatar from adminAvatarProps',
  );
  assert.ok(!bar.includes('seed={name}'), 'never the localized name');
});

test('the Avatar draws with the seed when there is one, so the prop cannot be ignored', () => {
  const avatar = readFileSync(new URL('../src/components/ui/Avatar.tsx', import.meta.url), 'utf8');
  assert.ok(avatar.includes('avatarHueIndex(seed'), 'the hue comes from the seed first');
});

test('the vendor header seeds from the vendor id too', () => {
  const bar = readFileSync(
    new URL('../src/features/session/presentation/components/VendorTopBar.tsx', import.meta.url),
    'utf8',
  );
  assert.ok(bar.includes('seed={avatarSeed(vendor?.id, vendorName)}'));
});
