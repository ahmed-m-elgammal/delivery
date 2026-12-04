import assert from 'node:assert/strict';
import { test } from 'node:test';
import { mapStatusFrom } from '../src/features/map/domain/mapStatus.ts';

const base = { idle: false, sourceLoaded: false, sourceFailed: false, timedOut: false };

test('loading until the map file has been read and the map is idle', () => {
  assert.equal(mapStatusFrom(base), 'loading');
  assert.equal(mapStatusFrom({ ...base, sourceLoaded: true }), 'loading');
  assert.equal(mapStatusFrom({ ...base, idle: true }), 'loading');
  assert.equal(mapStatusFrom({ ...base, idle: true, sourceLoaded: true }), 'ready');
});

test('a failed or blocked map file is an error, even when the map goes idle', () => {
  assert.equal(mapStatusFrom({ ...base, idle: true, sourceFailed: true }), 'error');
  assert.equal(mapStatusFrom({ ...base, idle: true, sourceLoaded: true, sourceFailed: true }), 'error');
});

test('a file that never answers becomes an error when the wait runs out', () => {
  assert.equal(mapStatusFrom({ ...base, timedOut: true }), 'error');
  assert.equal(mapStatusFrom({ ...base, idle: true, sourceLoaded: true, timedOut: true }), 'ready');
});
