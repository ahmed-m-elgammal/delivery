import assert from 'node:assert/strict';
import { test } from 'node:test';
import { customersLead } from '../src/features/admin-customers/presentation/plain-customers.ts';
import { ridersLead } from '../src/features/admin-riders/presentation/plain-riders.ts';

const count = (value: number) => String(value);

const page = (rows: unknown[], total: number) =>
  ({ rows, total, limit: 20, offset: 0, flagAt: 3, windowDays: 30 }) as never;

test('an empty customers page states no counts', () => {
  const lead = customersLead(page([], 0), { count });
  assert.equal(lead.key, 'admin.plain.customers.leadEmpty');
  assert.deepEqual(lead.vars, {});
});

test('a page filtered down to nothing also states no counts', () => {
  const lead = customersLead(page([], 24), { count });
  assert.equal(lead.key, 'admin.plain.customers.leadEmpty');
});

test('a page with customers and no flags keeps the shown-of-total sentence', () => {
  const rows = [{ flagged: false }] as never[];
  const lead = customersLead(page(rows, 1), { count });
  assert.equal(lead.key, 'admin.plain.customers.leadNone');
  assert.deepEqual(lead.vars, { shown: '1', total: '1' });
});

test('no riders at all states no counts', () => {
  const lead = ridersLead({ all: 0, requested: 0, approved: 0, rejected: 0, revoked: 0 }, { count });
  assert.equal(lead.key, 'admin.plain.riders.leadNone');
  assert.deepEqual(lead.vars, {});
});

test('riders keep their sentence once there is one', () => {
  const lead = ridersLead({ all: 1, requested: 0, approved: 1, rejected: 0, revoked: 0 }, { count });
  assert.equal(lead.key, 'admin.plain.riders.lead');
});
