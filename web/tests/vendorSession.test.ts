import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { loadVendorIdentity } from '../src/features/session/data/vendor-session-repository.ts';
import { buildVendorIdentity } from '../src/features/session/domain/vendor-session.ts';

type Reply = { data: unknown; error: { message: string } | null };

function fakeClient(userId: string | null, tables: Record<string, Reply>) {
  const query = (reply: Reply) => {
    const chain: Record<string, unknown> = {};
    for (const name of ['select', 'eq', 'order', 'limit']) chain[name] = () => chain;
    chain.maybeSingle = () => Promise.resolve(reply);
    chain.then = (resolve: (value: Reply) => unknown) => resolve(reply);
    return chain;
  };
  return {
    auth: { getUser: async () => ({ data: { user: userId ? { id: userId } : null }, error: null }) },
    from: (table: string) => query(tables[table]),
  } as unknown as SupabaseClient;
}

const ok = (data: unknown): Reply => ({ data, error: null });

test('identity takes names, branch id and the initial from the rows', () => {
  const identity = buildVendorIdentity(
    { id: 'v1', name: { ar: 'أبو طارق', en: 'abu tarek' } },
    { id: 'b1', name: 'El Salam' },
  );
  assert.equal(identity.branchId, 'b1');
  assert.equal(identity.initialEn, 'A');
  assert.equal(identity.initialAr, 'أ');
  assert.equal(identity.branchEn, 'El Salam');
});

test('identity falls back to the other language when one name is empty', () => {
  const identity = buildVendorIdentity({ id: 'v1', name: { en: 'Pizza Hub' } }, { id: 'b1', name: null });
  assert.equal(identity.nameAr, 'Pizza Hub');
  assert.equal(identity.initialAr, 'P');
});

test('a linked login reads vendor_staff, vendors, then the first branch', async () => {
  const client = fakeClient('u1', {
    vendor_staff: ok([{ vendor_id: 'v1' }]),
    vendors: ok({ id: 'v1', name: { ar: 'س', en: 'S' } }),
    vendor_branches: ok([{ id: 'b9', name: 'Main' }]),
  });
  const identity = await loadVendorIdentity(client);
  assert.equal(identity?.id, 'v1');
  assert.equal(identity?.branchId, 'b9');
});

test('a login with no vendor_staff row has no identity', async () => {
  const client = fakeClient('u1', { vendor_staff: ok([]) });
  assert.equal(await loadVendorIdentity(client), null);
});

test('a vendor with no active branch has no identity', async () => {
  const client = fakeClient('u1', {
    vendor_staff: ok([{ vendor_id: 'v1' }]),
    vendors: ok({ id: 'v1', name: { en: 'S' } }),
    vendor_branches: ok([]),
  });
  assert.equal(await loadVendorIdentity(client), null);
});

test('a read error is thrown, not mistaken for no branch', async () => {
  const client = fakeClient('u1', { vendor_staff: { data: null, error: { message: 'boom' } } });
  await assert.rejects(() => loadVendorIdentity(client));
});
