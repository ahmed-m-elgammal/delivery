import assert from 'node:assert/strict';
import { test } from 'node:test';
import { formatAmountFromPiasters, formatCount } from '../src/lib/format.ts';
import { piastersFrom } from '../src/features/menu-photo-import/domain/reviewDraft.ts';

test('money shows Western digits in English and Arabic; counts still follow the locale', () => {
  assert.equal(formatAmountFromPiasters(12550, 'ar'), '125.50');
  assert.equal(formatAmountFromPiasters(12550, 'en'), '125.50');
  assert.equal(formatAmountFromPiasters(150000, 'ar'), '1,500');
  assert.equal(formatCount(3, 'ar'), '٣');
});

test('typed prices accept Arabic-Indic digits and the Arabic decimal mark', () => {
  assert.equal(piastersFrom('١٢٥'), 12500);
  assert.equal(piastersFrom('١٢٥٫٥'), 12550);
  assert.equal(piastersFrom('125'), 12500);
});
