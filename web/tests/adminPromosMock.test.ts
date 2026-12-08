import assert from 'node:assert/strict';
import test from 'node:test';

import { MockPromosRepository } from '../src/features/admin-promos/data/mock-promos-repository.ts';

test('the demo queue has a code waiting, so the decision can be shown', async () => {
  const repository = new MockPromosRepository();

  const rows = await repository.listVendor();

  assert.equal(rows[0].status, 'pending');
  assert.equal(rows[0].approvedByName, null);
  assert.ok(rows.some((row) => row.status === 'rejected'));
  assert.ok(rows.some((row) => row.status === 'active'));
});

test('approving records who approved, rejecting names nobody', async () => {
  const repository = new MockPromosRepository();
  const waiting = (await repository.listVendor()).find((row) => row.status === 'pending');
  assert.ok(waiting);

  await repository.approve(waiting.id);

  const approved = (await repository.listVendor()).find((row) => row.id === waiting.id);
  assert.equal(approved?.status, 'active');
  assert.equal(approved?.approvedByName, 'Marketak');

  const next = new MockPromosRepository();
  await next.reject(waiting.id);
  const rejected = (await next.listVendor()).find((row) => row.id === waiting.id);
  assert.equal(rejected?.status, 'rejected');
  assert.equal(rejected?.approvedByName, null);
});

test('the platform list keeps the codes the admin form writes', async () => {
  const repository = new MockPromosRepository();
  const before = await repository.list();

  await repository.save({
    id: null,
    code: 'NEWCODE',
    appliesTo: 'products',
    discountType: 'fixed',
    value: '25',
    maxDiscount: '',
    totalLimit: '',
    startDay: '2026-12-08',
    endDay: '2026-12-20',
    reuseMode: 'single_use',
  });

  const after = await repository.list();
  assert.equal(after.length, before.length + 1);
  assert.equal(after[0].code, 'NEWCODE');
  assert.equal(after[0].value, 2500);
  assert.equal(after[0].state, 'live');
});
