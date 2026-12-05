import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  foldedActiveCount,
  splitChips,
  type FilterChip,
} from '../src/components/ui/filter-bar-model.ts';

const chip = (key: string, over: Partial<FilterChip> = {}): FilterChip => ({
  key,
  label: key,
  active: false,
  onSelect: () => undefined,
  ...over,
});

test('the bar keeps the first filters in order and folds the rest', () => {
  const chips = ['all', 'placed', 'accepted', 'ready', 'out'].map((key) => chip(key));
  const { shown, folded } = splitChips(chips, 3);
  assert.deepEqual(shown.map((one) => one.key), ['all', 'placed', 'accepted']);
  assert.deepEqual(folded.map((one) => one.key), ['ready', 'out']);
});

test('a pinned filter stays on the bar past the limit', () => {
  const chips = [chip('all', { pinned: true }), chip('placed'), chip('accepted')];
  const { shown, folded } = splitChips(chips, 1);
  // the pinned chip does not take the one slot the others are measured against
  assert.deepEqual(shown.map((one) => one.key), ['all', 'placed']);
  assert.deepEqual(folded.map((one) => one.key), ['accepted']);
});

test('nothing folds when the limit is not reached', () => {
  const { shown, folded } = splitChips([chip('a'), chip('b')], 8);
  assert.equal(shown.length, 2);
  assert.equal(folded.length, 0);
});

test('the more control counts only the folded filters that are on', () => {
  const folded = [chip('delivery', { active: true }), chip('pickup'), chip('all')];
  assert.equal(foldedActiveCount(folded), 1);
  assert.equal(foldedActiveCount([]), 0);
});

test('an "all" chip that is on does not count as a hidden filter', () => {
  const folded = [chip('all', { active: true, counts: false }), chip('pickup')];
  assert.equal(foldedActiveCount(folded), 0);
});
