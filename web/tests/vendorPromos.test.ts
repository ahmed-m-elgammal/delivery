// The vendor promo screen reads vendor_promos_list and writes through
// vendor_set_promo_active (0141). Both calls carry their exact arguments, the
// row maps to the screen's shape, and the switch can only ever ask for approval
// or take a live code off: nothing here can make a code live.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  VendorPromosError,
  createSupabaseVendorPromosRepository,
} from '../src/features/promos/data/vendor-promos-repository.ts';
import {
  isLive,
  newPromoFields,
  parseVendorPromo,
  switchDirection,
  validateNewPromo,
  type NewPromo,
  type Promo,
  type RawVendorPromo,
} from '../src/features/promos/domain/promos.ts';

const raw: RawVendorPromo = {
  id: 'p1',
  code: 'GRILL10',
  applies_to: 'both',
  discount_type: 'free_delivery',
  value: null,
  max_discount: null,
  total_limit: null,
  starts_at: '2026-12-01',
  expires_at: '2026-12-31',
  status: 'active',
  approved_by_name: 'Marketak admin',
  redemptions: '2',
};

test('a row maps to the screen shape, free delivery carrying no value', () => {
  const promo = parseVendorPromo(raw);
  assert.equal(promo.kind, 'delivery');
  assert.equal(promo.value, 0);
  assert.equal(promo.redemptions, 2);
  assert.equal(promo.approvedBy, 'Marketak admin');
  assert.equal(promo.startsAt, '2026-12-01');
});

test('an unknown status falls back to draft rather than showing nothing', () => {
  assert.equal(parseVendorPromo({ ...raw, status: 'something-new' }).status, 'draft');
});

test('the switch asks for approval or off, and never for live', () => {
  // the shared fixture's window closed on 2026-12-31, and a promo whose window
  // has closed cannot be switched either way - so on 1 January 2027 this test
  // began failing on a date rather than on a behaviour. The question here is the
  // status, so the window is pinned open: a fixed far date, not now plus a day,
  // so it cannot expire again in a different way.
  const base: Promo = { ...parseVendorPromo(raw), expiresAt: '2099-12-31' };
  assert.equal(switchDirection({ ...base, status: 'draft' }), true);
  assert.equal(switchDirection({ ...base, status: 'active' }), false);
  assert.equal(switchDirection({ ...base, status: 'pending' }), null);
  assert.equal(switchDirection({ ...base, status: 'rejected' }), null);
  // a live code whose last day has passed cannot be switched either way
  assert.equal(switchDirection({ ...base, status: 'active', expiresAt: '2026-01-01' }), null);
});

test('a code is live only inside its dates', () => {
  const base: Promo = parseVendorPromo(raw);
  assert.equal(isLive(base, '2026-12-15'), true);
  assert.equal(isLive(base, '2027-01-01'), false);
  assert.equal(isLive({ ...base, startsAt: '2026-12-20' }, '2026-12-15'), false);
});

interface Call {
  name: string;
  params: Record<string, unknown>;
}

function fakeClient(answer: { data?: unknown; error?: { message: string } | null }): {
  client: SupabaseClient;
  calls: Call[];
} {
  const calls: Call[] = [];
  const client = {
    async rpc(name: string, params: Record<string, unknown>) {
      calls.push({ name, params });
      return { data: answer.data ?? null, error: answer.error ?? null };
    },
  };
  return { client: client as unknown as SupabaseClient, calls };
}

test('the list sends the branch, and reads back the vendor promos', async () => {
  const { client, calls } = fakeClient({ data: [raw] });
  const repository = createSupabaseVendorPromosRepository(client);

  const promos = await repository.list('fe720000-0000-4000-8000-00000000000a');

  assert.equal(calls[0].name, 'vendor_promos_list');
  assert.deepEqual(calls[0].params, { p_branch_id: 'fe720000-0000-4000-8000-00000000000a' });
  assert.equal(promos.length, 1);
  assert.equal(promos[0].code, 'GRILL10');
});

test('a build with no promos reads an empty list, not an error', async () => {
  const { client } = fakeClient({ data: null });
  const repository = createSupabaseVendorPromosRepository(client);
  assert.deepEqual(await repository.list('b1'), []);
});

test('the switch sends the promo and the direction it was asked for', async () => {
  const { client, calls } = fakeClient({ data: null });
  const repository = createSupabaseVendorPromosRepository(client);

  await repository.setActive('p1', true);

  assert.equal(calls[0].name, 'vendor_set_promo_active');
  assert.deepEqual(calls[0].params, { p_promo_id: 'p1', p_active: true });
});

test('a refusal keeps the server code so the screen can name it', async () => {
  const { client } = fakeClient({ error: { message: 'vendor_promo:promo_expired' } });
  const repository = createSupabaseVendorPromosRepository(client);

  await assert.rejects(
    () => repository.setActive('p1', true),
    (error: unknown) => error instanceof VendorPromosError && error.code === 'promo_expired',
  );
});

const draft: NewPromo = {
  code: 'GRILL10',
  kind: 'percent',
  value: '15',
  startDay: '2026-12-01',
  endDay: '2026-12-31',
};

test('a new code is checked before it is sent', () => {
  assert.equal(validateNewPromo(draft), null);
  assert.equal(validateNewPromo({ ...draft, code: '' }), 'promo_code_required');
  assert.equal(validateNewPromo({ ...draft, code: 'ab' }), 'promo_code_invalid');
  assert.equal(validateNewPromo({ ...draft, value: '0' }), 'promo_value_invalid');
  assert.equal(validateNewPromo({ ...draft, value: '101' }), 'promo_value_invalid');
  assert.equal(validateNewPromo({ ...draft, kind: 'fixed', value: '0.5' }), null);
  assert.equal(validateNewPromo({ ...draft, endDay: '2026-11-30' }), 'promo_dates_invalid');
  // a vendor code is products-only: delivery is refused before it is sent
  assert.equal(validateNewPromo({ ...draft, kind: 'delivery', value: '' }), 'promo_products_only');
});

test('a vendor code always targets the products, and a fixed one is money', () => {
  assert.equal(newPromoFields(draft).p_applies_to, 'products');
  assert.equal(newPromoFields({ ...draft, kind: 'fixed', value: '12.5' }).p_applies_to, 'products');
  assert.equal(newPromoFields({ ...draft, kind: 'fixed', value: '12.5' }).p_value, 1250);
  assert.equal(newPromoFields(draft).p_discount_type, 'percent');
});

test('creating a code sends the branch and the fields, and never a status', async () => {
  const { client, calls } = fakeClient({ data: null });
  const repository = createSupabaseVendorPromosRepository(client);

  await repository.create('b1', newPromoFields(draft));

  assert.equal(calls[0].name, 'vendor_create_promo');
  assert.equal(calls[0].params.p_branch_id, 'b1');
  assert.equal(calls[0].params.p_code, 'GRILL10');
  assert.equal('status' in calls[0].params, false);
  assert.equal('p_status' in calls[0].params, false);
});
