import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  formatAmountFromPiasters,
  formatClock,
  formatCount,
  formatCountdown,
  formatDate,
  formatDay,
  toLocaleDigits,
  westernDigits,
} from '../src/lib/format.ts';
import { piastersFrom } from '../src/features/menu-photo-import/domain/reviewDraft.ts';

test('every number shows Western digits in English and Arabic', () => {
  assert.equal(formatAmountFromPiasters(12550, 'ar'), '125.50');
  assert.equal(formatAmountFromPiasters(12550, 'en'), '125.50');
  assert.equal(formatAmountFromPiasters(150000, 'ar'), '1,500');
  assert.equal(formatCount(3, 'ar'), '3');
  assert.equal(formatCountdown(48, 'ar'), '0:48');
  assert.equal(formatDate('2027-01-31', 'ar'), '31-01-2027');
  assert.equal(formatClock('2026-12-04T20:04:00', 'ar'), '8:04 م');
  assert.equal(formatDay('2027-01-07', 'ar').match(/[\u0660-\u0669]/), null);
  assert.equal(toLocaleDigits('٣:٠٤', 'ar'), '3:04');
});

test('westernDigits converts Arabic-Indic, Persian digits and Arabic separators', () => {
  assert.equal(westernDigits('١٢٣٫٥٠'), '123.50');
  assert.equal(westernDigits('۱۲۳'), '123');
  assert.equal(westernDigits('١٬٥٠٠'), '1,500');
  assert.equal(westernDigits('abc 42'), 'abc 42');
});

test('typed prices accept Arabic-Indic digits and the Arabic decimal mark', () => {
  assert.equal(piastersFrom('١٢٥'), 12500);
  assert.equal(piastersFrom('١٢٥٫٥'), 12550);
  assert.equal(piastersFrom('125'), 12500);
});
