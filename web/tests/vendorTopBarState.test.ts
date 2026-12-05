import assert from 'node:assert/strict';
import { test } from 'node:test';
import { topbarStatus } from '../src/features/session/domain/topbar-status.ts';

test('an open branch says open, and where that comes from', () => {
  const status = topbarStatus({ isOpen: true, closedByClosure: false, paused: false });
  assert.equal(status.statusKey, 'header.vendorStatusOpen');
  assert.equal(status.statusTone, 'success');
  assert.equal(status.reasonKey, 'topbar.statusByHours');
});

test('an open branch is quiet, so a phone prints nothing for it', () => {
  assert.equal(topbarStatus({ isOpen: true, closedByClosure: false, paused: false }).quiet, true);
});

test('a branch closed by its hours says so, without blaming a closure', () => {
  const status = topbarStatus({ isOpen: false, closedByClosure: false, paused: false });
  assert.equal(status.statusKey, 'header.vendorStatusClosed');
  assert.equal(status.statusTone, 'neutral');
  assert.equal(status.reasonKey, 'topbar.statusByHours');
  assert.equal(status.quiet, false);
});

test('a branch closed by a closure names the closure', () => {
  const status = topbarStatus({ isOpen: false, closedByClosure: true, paused: false });
  assert.equal(status.reasonKey, 'topbar.statusClosure');
});

test('the manual pause never changes the branch pill', () => {
  const off = topbarStatus({ isOpen: true, closedByClosure: false, paused: false });
  const on = topbarStatus({ isOpen: true, closedByClosure: false, paused: true });
  assert.deepEqual(on, off);
});
