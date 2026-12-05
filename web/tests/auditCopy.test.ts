import { test } from 'node:test';
import assert from 'node:assert/strict';
import { describeDiff, humanizeAction, humanizeCode, looksLikeCode } from '../src/features/admin-audit/domain/audit.ts';

test('a snake_case action code reads as words, without its namespace', () => {
  assert.equal(humanizeAction('admin_assign_rider'), 'Assign rider');
  assert.equal(humanizeCode('order_parts'), 'Order parts');
  assert.equal(humanizeCode('vendor_closed'), 'Vendor closed');
});

test('only a code is rewritten, so a name keeps its own words', () => {
  assert.equal(looksLikeCode('customer_refused'), true);
  assert.equal(looksLikeCode('Pizza Corner'), false);
  assert.equal(looksLikeCode('MK-1069'), false);
  assert.equal(looksLikeCode(''), false);
});

test('the details say yes and no instead of true and false', () => {
  const pairs = describeDiff({ out_of_stock: true, reason: 'customer_refused' });
  const yes = pairs.find((pair) => pair.key === 'out_of_stock');
  const reason = pairs.find((pair) => pair.key === 'reason');
  assert.equal(yes?.valueLabelKey, 'admin.audit.yes');
  assert.equal(reason?.valueLabelKey, 'admin.audit.reason.customer_refused');
});
