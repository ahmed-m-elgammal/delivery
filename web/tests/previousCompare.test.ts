import assert from 'node:assert/strict';
import { test } from 'node:test';
import { percentChange } from '../src/features/admin-growth/domain/previous-compare.ts';

test('a change is measured against the window before it', () => {
  assert.equal(percentChange(120, 100), 20);
  assert.equal(percentChange(80, 100), -20);
  assert.equal(percentChange(100, 100), 0);
});

test('a bigger previous window still gives a readable percentage', () => {
  assert.equal(Math.round(percentChange(150_000, 100_000) ?? 0), 50);
});

test('no earlier figure means no percentage', () => {
  assert.equal(percentChange(120, null), null);
  assert.equal(percentChange(null, 100), null);
  assert.equal(percentChange(null, null), null);
});

test('an empty previous window is not divided by zero', () => {
  assert.equal(percentChange(120, 0), null);
});

test('a negative earlier figure is measured by its size, not its sign', () => {
  assert.equal(percentChange(-50, -100), 50);
});
