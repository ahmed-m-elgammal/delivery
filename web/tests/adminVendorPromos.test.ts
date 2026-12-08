// The admin's side of a vendor promo (0142): the queue read, the two decisions,
// and the shape a row arrives in. The decisions send one id and nothing else,
// so no status ever travels from the browser.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  PromosError,
  createSupabasePromosRepository,
  parseVendorPromo,
} from '../src/features/admin-promos/data/promos-repository.ts';
import {
  canDecide,
  failureFor,
  type VendorPromo,
} from '../src/features/admin-promos/domain/promos.ts';

const row = {
  id: 'p1',
  code: 'GRILL10',
  vendorName: { ar: 'مطعم', en: 'Grill House' },
  appliesTo: 'products',
  discountType: 'percent',
  value: 10,
  maxDiscount: null,
  totalLimit: null,
  startsAt: '2026-12-01T00:00:00Z',
  expiresAt: '2026-12-31T00:00:00Z',
  status: 'pending',
  approvedByName: null,
  uses: 3,
  discountGiven: 1500,
};

test('a queue row keeps the vendor name, its status and who approved it', () => {
  const promo = parseVendorPromo(row);
  assert.equal(promo.vendorName.en, 'Grill House');
  assert.equal(promo.vendorName.ar, 'مطعم');
  assert.equal(promo.status, 'pending');
  assert.equal(promo.approvedByName, null);
  assert.equal(promo.uses, 3);
  assert.equal(promo.discountGiven, 1500);
});

test('a vendor name given in one language fills both', () => {
  const promo = parseVendorPromo({ ...row, vendorName: { ar: 'مطعم' } });
  assert.equal(promo.vendorName.en, 'مطعم');
});

test('only a submission that is still waiting can be decided', () => {
  const base = parseVendorPromo(row) as VendorPromo;
  assert.equal(canDecide(base), true);
  for (const status of ['draft', 'active', 'rejected', 'expired'] as const) {
    assert.equal(canDecide({ ...base, status }), false);
  }
});

test('the decisions are named by the server and carry no status from the browser', async () => {
  const calls: { name: string; params: Record<string, unknown> }[] = [];
  const client = {
    async rpc(name: string, params: Record<string, unknown>) {
      calls.push({ name, params });
      return { data: [], error: null };
    },
  } as unknown as SupabaseClient;
  const repository = createSupabasePromosRepository(client);

  await repository.listVendor();
  await repository.approve('p1');
  await repository.reject('p2');

  assert.deepEqual(calls.map((call) => call.name), [
    'admin_vendor_promos',
    'admin_approve_vendor_promo',
    'admin_reject_vendor_promo',
  ]);
  assert.deepEqual(calls[1].params, { p_promo_id: 'p1' });
  assert.deepEqual(calls[2].params, { p_promo_id: 'p2' });
});

test('a refusal keeps the server code so the screen can name it', async () => {
  const client = {
    async rpc() {
      return { data: null, error: { message: 'admin_promos:promo_not_pending' } };
    },
  } as unknown as SupabaseClient;
  const repository = createSupabasePromosRepository(client);

  await assert.rejects(
    () => repository.approve('p1'),
    (error: unknown) => error instanceof PromosError && error.code === 'promo_not_pending',
  );
});

test('the two new refusal codes are typed, not dumped as failed', () => {
  assert.equal(failureFor({ message: 'admin_promos:promo_not_vendor' }), 'promo_not_vendor');
  assert.equal(failureFor({ message: 'admin_promos:promo_not_pending' }), 'promo_not_pending');
  assert.equal(failureFor({ message: 'admin_promos:promo_products_only' }), 'promo_products_only');
});
