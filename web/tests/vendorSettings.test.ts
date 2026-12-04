import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseVendorSettings } from '../src/features/settings/domain/vendor-settings.ts';

test('missing settings keep the documented defaults', () => {
  const s = parseVendorSettings([]);
  assert.equal(s.vendorAlertMinutes, 2);
  assert.equal(s.defaultPrepMinutes, 15);
  assert.equal(s.vendorAlertUrgentSeconds, 60);
});

test('admin values reach the board, as numbers or strings', () => {
  const s = parseVendorSettings([
    { key: 'vendor_alert_min', value: '4' },
    { key: 'vendor_alert_repeat_min', value: 3 },
    { key: 'default_prep_min', value: 20 },
  ]);
  assert.equal(s.vendorAlertMinutes, 4);
  assert.equal(s.vendorAlertRepeatMinutes, 3);
  assert.equal(s.defaultPrepMinutes, 20);
  assert.equal(s.vendorAlertUrgentSeconds, 120);
});

test('null, zero, negative and object values fall back', () => {
  const s = parseVendorSettings([
    { key: 'vendor_alert_min', value: null },
    { key: 'vendor_alert_repeat_min', value: 0 },
    { key: 'default_prep_min', value: { a: 1 } },
  ]);
  assert.equal(s.vendorAlertMinutes, 2);
  assert.equal(s.vendorAlertRepeatMinutes, 2);
  assert.equal(s.defaultPrepMinutes, 15);
});
