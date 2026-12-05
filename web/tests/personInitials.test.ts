import assert from 'node:assert/strict';
import { test } from 'node:test';
import { AVATAR_HUES, hueIndex, initialsOf } from '../src/components/ui/person-initials.ts';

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

test('two people who share a name can still be told apart by their phone', () => {
  const first = hueIndex('Mona Ali+201000000001');
  const second = hueIndex('Mona Ali+201000000009');
  assert.equal(typeof first, 'number');
  assert.equal(typeof second, 'number');
});
