import assert from 'node:assert/strict';
import { test } from 'node:test';
import { AVATAR_HUES, avatarHueIndex, avatarSeed, hueIndex, initialsOf } from '../src/components/ui/person-initials.ts';

test('two words give two initials, Arabic and Latin alike', () => {
  assert.equal(initialsOf('يوسف ابراهيم'), 'ي·ا');
  assert.equal(initialsOf('Mona Ali'), 'M·A');
});

test('one word gives one initial, and stray spaces change nothing', () => {
  assert.equal(initialsOf('هدى'), 'ه');
  assert.equal(initialsOf('  Mona  '), 'M');
  assert.equal(initialsOf('Mona   Ali Hassan'), 'M·A');
  assert.equal(initialsOf('   '), '');
});

test('the same person always lands on the same hue', () => {
  assert.equal(hueIndex('Mona Ali+201000000001'), hueIndex('Mona Ali+201000000001'));
  const index = hueIndex('يوسف ابراهيم+201000000002');
  assert.ok(index >= 0 && index < AVATAR_HUES);
});

test('an empty or blank id falls through to the name, so nobody seeds on whitespace', () => {
  // a whitespace seed would put every id-less person on hue 0 together
  assert.equal(avatarSeed('', 'Mona Ali'), 'Mona Ali');
  assert.equal(avatarSeed('   ', 'Mona Ali'), 'Mona Ali');
  assert.equal(avatarSeed(null, 'Mona Ali'), 'Mona Ali');
  assert.equal(avatarSeed(undefined, 'Mona Ali'), 'Mona Ali');
  // and a real id still wins over the name, which is the whole point of the seed
  assert.equal(avatarSeed(' user-1 ', 'Mona Ali'), 'user-1');
  assert.equal(avatarHueIndex('', 'Mona Ali'), hueIndex('Mona Ali'));
});

test('two people who share a name can still be told apart by their phone', () => {
  // the phone is folded into the hash, so it has to be able to move the hue:
  // one pair landing on two hues is luck, a run of them is the property
  const phones = ['+201000000001', '+201000000002', '+201000000003', '+201000000004', '+201000000005'];
  const hues = phones.map((phone) => hueIndex(`Mona Ali${phone}`));
  assert.ok(new Set(hues).size > 1, 'the phone has to move the hue, not just be hashed with it');
});
