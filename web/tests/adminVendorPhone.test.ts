// The vendor phone: where it comes from, and what the screen does when there is
// none. The number is the shop's own, kept on its branches (vendor_branches
// .phones, 0003) and edited by the shop from its dashboard (0051), so the
// console reads it beside the vendor list instead of holding a copy.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  createSupabaseVendorsRepository,
  parseVendorRow,
} from '../src/features/admin-vendors/data/supabase-vendors-repository.ts';
import { firstPhone, telHref } from '../src/features/admin-vendors/domain/vendors.ts';

const VENDOR_ROW: Parameters<typeof parseVendorRow>[0] = {
  id: 'v-1',
  slug: 'abu-tarek',
  type_code: 'restaurant',
  name: { ar: 'أبو طارق', en: 'Abu Tarek' },
  status: 'active',
  delivery_mode: 'platform_riders',
  is_busy: false,
  branch_count: 2,
  staff_count: 1,
  orders_today: 3,
  orders_today_cancelled: 0,
};

/** A client that answers the vendors RPC and the branch read the way the database does. */
function fakeClient(vendors: unknown[], branches: unknown[] | { error: { message: string } }) {
  const calls: string[] = [];
  return {
    calls,
    client: {
      rpc: (name: string) => {
        calls.push(`rpc:${name}`);
        return Promise.resolve({ data: vendors, error: null });
      },
      from: (table: string) => {
        calls.push(`from:${table}`);
        const chain = {
          select: () => chain,
          in: () => chain,
          order: () =>
            Promise.resolve(
              Array.isArray(branches)
                ? { data: branches, error: null }
                : { data: null, error: branches.error },
            ),
        };
        return chain;
      },
    } as never,
  };
}

test('a vendor row on its own carries no phone: the number lives on its branches', () => {
  const vendor = parseVendorRow(VENDOR_ROW);
  assert.deepEqual(vendor.phones, []);
  assert.equal(firstPhone(vendor), null);
});

test('the list reads the branch numbers beside the vendors, one per branch, in branch order', async () => {
  const { calls, client } = fakeClient([VENDOR_ROW], [
    { vendor_id: 'v-1', name: 'Arish', phones: ['+20643720001'] },
    { vendor_id: 'v-1', name: 'El Rawda', phones: ['+201000000001', '+20643720001'] },
  ]);
  const repository = createSupabaseVendorsRepository(client);

  const [vendor] = await repository.list();
  assert.deepEqual(calls, ['rpc:admin_vendors_list', 'from:vendor_branches']);
  // the same number on two branches is one number to call
  assert.deepEqual(vendor.phones, [
    { branch: 'Arish', number: '+20643720001' },
    { branch: 'El Rawda', number: '+201000000001' },
  ]);
  assert.equal(firstPhone(vendor)?.number, '+20643720001');
});

test('a shop whose branches hold no number answers an empty list, not null', async () => {
  const { client } = fakeClient([VENDOR_ROW], [
    { vendor_id: 'v-1', name: 'main', phones: [] },
    { vendor_id: 'v-1', name: 'second', phones: null },
  ]);
  const repository = createSupabaseVendorsRepository(client);

  const [vendor] = await repository.list();
  assert.deepEqual(vendor.phones, []);
});

test('a failed branch read is not the same as a shop with no number', async () => {
  // "no phone on file" is a statement about the shop. A read that failed must
  // not make it, or the operator stops looking for a number that exists.
  const { client } = fakeClient([VENDOR_ROW], { error: { message: 'permission denied' } });
  const repository = createSupabaseVendorsRepository(client);

  const [vendor] = await repository.list();
  assert.equal(vendor.phones, null);
  // and the vendor list itself still arrives
  assert.equal(vendor.nameEn, 'Abu Tarek');
});

test('a tel: link is what a phone dials: digits and a leading plus, nothing else', () => {
  assert.equal(telHref('+20 100 000 0001'), 'tel:+201000000001');
  assert.equal(telHref('+20643720001'), 'tel:+20643720001');
  assert.equal(telHref('0100-000-0001'), 'tel:01000000001');
});
