import assert from 'node:assert/strict';
import test from 'node:test';
import { afterFailure, screenBody } from '../src/components/ui/stale-state.ts';
import { liveMinutes } from '../src/features/admin-ops/domain/ops-insight.ts';
import { enRefresh } from '../src/i18n/en-refresh.ts';
import { arRefresh } from '../src/i18n/ar-refresh.ts';

test('a refresh that fails with rows on screen keeps them and marks them stale', () => {
  assert.deepEqual(afterFailure(true), { status: 'ready', stale: true });
});

test('a first load that fails is the error state, never the banner', () => {
  assert.deepEqual(afterFailure(false), { status: 'error', stale: false });
});

test('a duration counts on from the asOf the payload was measured at', () => {
  const asOf = '2026-12-05T09:00:00.000Z';
  const at = (ms: number) => new Date(asOf).getTime() + ms;
  assert.equal(liveMinutes(30, asOf, at(0)), 30);
  assert.equal(liveMinutes(30, asOf, at(60_000)), 31);
  assert.equal(liveMinutes(30, asOf, at(600_000)), 40);
});

test('a clock behind the payload never runs a duration backwards', () => {
  const asOf = '2026-12-05T09:00:00.000Z';
  assert.equal(liveMinutes(30, asOf, new Date(asOf).getTime() - 60_000), 30);
});

test('the banner says one approved sentence in each language', () => {
  assert.equal(enRefresh['common.stale'], "Can't refresh. What's below may be out of date.");
  assert.equal(arRefresh['common.stale'], 'معرفناش نحدّث. الأوقات اللي تحت ممكن تكون قديمة.');
});

test('a not-allowed answer is the error state, never the banner', () => {
  assert.deepEqual(afterFailure(true, 'notAllowed'), { status: 'error', stale: false });
  assert.deepEqual(afterFailure(false, 'notAllowed'), { status: 'error', stale: false });
});

test('a stale screen renders its rows, with the banner above them', () => {
  // the acceptance line for the wave: if a screen ever shows the banner instead
  // of the rows, this is the assertion that fails
  assert.equal(screenBody(afterFailure(true)), 'rows');
  assert.equal(screenBody(afterFailure(false)), 'error');
  assert.equal(screenBody(afterFailure(true, 'notAllowed')), 'error');
});
