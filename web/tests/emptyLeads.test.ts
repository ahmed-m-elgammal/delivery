import assert from 'node:assert/strict';
import { test } from 'node:test';
import { customersLead } from '../src/features/admin-customers/presentation/plain-customers.ts';
import { countNoun as countNounOf } from '../src/features/admin-ops/domain/counts-copy.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { ridersLead } from '../src/features/admin-riders/presentation/plain-riders.ts';

const count = (value: number) => String(value);
const tEn = (key: string, vars: Record<string, string | number> = {}) =>
  (enCountsPlural[key] ?? key).replace(/\{(\w+)\}/g, (_, k: string) => String(vars[k] ?? ''));
const customerFormat = {
  count,
  countNoun: (value: number, noun: 'customer' | 'order' | 'day' | 'lastDays' | 'flaggedGroup' | 'refusedOrder') =>
    countNounOf(tEn, 'en', value, noun),
};

const page = (rows: unknown[], total: number) =>
  ({ rows, total, limit: 20, offset: 0, flagAt: 3, windowDays: 30 }) as never;

test('an empty customers page states no counts', () => {
  const lead = customersLead(page([], 0), customerFormat);
  assert.equal(lead.key, 'admin.plain.customers.leadEmpty');
  assert.deepEqual(lead.vars, {});
});

test('a page filtered down to nothing also states no counts', () => {
  const lead = customersLead(page([], 24), customerFormat);
  assert.equal(lead.key, 'admin.plain.customers.leadEmpty');
});

test('a page with customers and no flags keeps the shown-of-total sentence', () => {
  const rows = [{ flagged: false }] as never[];
  const lead = customersLead(page(rows, 1), customerFormat);
  assert.equal(lead.key, 'admin.plain.customers.leadNone');
  assert.deepEqual(lead.vars, { shown: '1', totalCustomers: '1 customer' });
});

test('no riders at all states no counts', () => {
  const lead = ridersLead({ all: 0, requested: 0, approved: 0, rejected: 0, revoked: 0 }, { count });
  assert.equal(lead.key, 'admin.plain.riders.leadNone');
  assert.deepEqual(lead.vars, {});
});

test('riders keep their sentence once there is one, in the singular', () => {
  const lead = ridersLead({ all: 1, requested: 0, approved: 1, rejected: 0, revoked: 0 }, { count });
  assert.equal(lead.key, 'admin.plain.riders.lead.one');
  assert.deepEqual(lead.vars, { total: '1' });
});

test('two riders take the plural sentence', () => {
  const lead = ridersLead({ all: 2, requested: 0, approved: 2, rejected: 0, revoked: 0 }, { count });
  assert.equal(lead.key, 'admin.plain.riders.lead.other');
});

test('the English lead is singular at one and plural at two and eleven', () => {
  const plural = (value: number) => new Intl.PluralRules('en').select(value);
  const counts = (all: number) => ({ all, requested: 0, approved: all, rejected: 0, revoked: 0 });
  assert.equal(ridersLead(counts(1), { count, plural }).key, 'admin.plain.riders.lead.one');
  assert.equal(ridersLead(counts(2), { count, plural }).key, 'admin.plain.riders.lead.other');
  assert.equal(ridersLead(counts(11), { count, plural }).key, 'admin.plain.riders.lead.other');
});
