import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  columnPlainKey,
  vendorBoardLead,
} from '../src/features/orders/presentation/plain-vendor-board.ts';

const f = { count: (value: number) => String(value), countNoun: (value: number) => String(value) };

test('the lead names what is waiting for the vendor', () => {
  const lead = vendorBoardLead({ toAccept: 2, preparing: 3, ready: 1 }, f);
  assert.equal(lead.key, 'vendor.plain.board.lead');
  assert.deepEqual(lead.vars, { toAccept: '2', preparing: '3', ready: '1' });
});

test('a quiet board says nothing is waiting', () => {
  const lead = vendorBoardLead({ toAccept: 0, preparing: 0, ready: 0 }, f);
  assert.equal(lead.key, 'vendor.plain.board.leadQuiet');
});

test('each column gets its own plain line', () => {
  assert.equal(columnPlainKey('new'), 'vendor.plain.board.column.new');
  assert.equal(columnPlainKey('preparing'), 'vendor.plain.board.column.preparing');
  assert.equal(columnPlainKey('ready'), 'vendor.plain.board.column.ready');
  assert.equal(columnPlainKey('out'), 'vendor.plain.board.column.out');
});
