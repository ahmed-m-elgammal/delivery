import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminCustomer } from '../src/features/admin-customers/domain/customers.ts';
import { customerHintKey, topRefusers } from '../src/features/admin-customers/presentation/plain-customers.ts';

function customer(id: string, over: Partial<AdminCustomer> = {}): AdminCustomer {
  return {
    id,
    name: `name-${id}`,
    email: `${id}@example.test`,
    phone: '',
    orders: 3,
    delivered: 3,
    lost: 0,
    open: 0,
    lastOrderAt: null,
    refusals: 0,
    refusalsTotal: 0,
    lastRefusalAt: null,
    flagged: false,
    isBlocked: false,
    ...over,
  };
}

test('each customer gets a plain line, blocked before flagged', () => {
  assert.equal(customerHintKey(customer('a')), 'admin.plain.customers.hint.ok');
  assert.equal(customerHintKey(customer('b', { flagged: true })), 'admin.plain.customers.hint.flagged');
  assert.equal(
    customerHintKey(customer('c', { flagged: true, isBlocked: true })),
    'admin.plain.customers.hint.blocked',
  );
});

test('the biggest refusers come first and quiet customers are left out', () => {
  const rows = topRefusers(
    [customer('a', { refusals: 1 }), customer('b', { refusals: 5 }), customer('c')],
    (row) => row.name,
  );
  assert.deepEqual(rows.map((row) => row.id), ['b', 'a']);
  assert.equal(rows[0]?.label, 'name-b');
});

test('the refusal bars stop at six customers', () => {
  const many = Array.from({ length: 9 }, (_, index) => customer(`c${index}`, { refusals: index + 1 }));
  assert.equal(topRefusers(many, (row) => row.name).length, 6);
});
