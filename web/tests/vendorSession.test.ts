// The session's stores and the store it acts for. The dashboard used to read one
// vendor_staff row (limit 1, oldest membership) and call that the vendor, so a
// login that covers two stores acted for the older one everywhere and nothing on
// the screen said so. The choice is now explicit: one store is that store, more
// than one is asked, and a stored choice is only honoured while the person is
// still staff of it.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { loadVendorStores } from '../src/features/session/data/vendor-session-repository.ts';
import {
  actingStore,
  buildStoreIdentity,
  buildVendorIdentity,
  buildVendorStores,
  firstBranch,
  type VendorStore,
} from '../src/features/session/domain/vendor-session.ts';

type Reply = { data: unknown; error: { message: string } | null };

function fakeClient(userId: string | null, tables: Record<string, Reply>) {
  const query = (reply: Reply) => {
    const chain: Record<string, unknown> = {};
    for (const name of ['select', 'eq', 'order', 'limit', 'in']) chain[name] = () => chain;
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

const store = (id: string, branches: Array<{ id: string; vendor_id: string; name: string | null }> = []): VendorStore =>
  buildVendorStores([{ id, name: { ar: `ع ${id}`, en: `S ${id}` } }], branches)[0];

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

test('a store the session already resolved builds the same identity', () => {
  const identity = buildStoreIdentity(store('v1', [{ id: 'b9', vendor_id: 'v1', name: 'Main' }]), {
    id: 'b9',
    name: 'Main',
  });
  assert.equal(identity.id, 'v1');
  assert.equal(identity.branchId, 'b9');
  assert.equal(identity.nameEn, 'S v1');
});

test('a login that covers one store reads that store and its active branch', async () => {
  const client = fakeClient('u1', {
    vendor_staff: ok([{ vendor_id: 'v1' }]),
    vendors: ok([{ id: 'v1', name: { ar: 'س', en: 'S' } }]),
    vendor_branches: ok([{ id: 'b9', vendor_id: 'v1', name: 'Main' }]),
  });
  const stores = await loadVendorStores(client);
  assert.equal(stores.length, 1);
  assert.equal(stores[0].id, 'v1');
  assert.deepEqual(stores[0].branches, [{ id: 'b9', name: 'Main' }]);
  assert.equal(actingStore(stores, null), 'v1');
});

test('a login that covers two stores reads both, oldest membership first', async () => {
  const client = fakeClient('u1', {
    vendor_staff: ok([{ vendor_id: 'v2' }, { vendor_id: 'v1' }]),
    // the vendor rows come back in an order of the database's choosing
    vendors: ok([
      { id: 'v1', name: { en: 'One' } },
      { id: 'v2', name: { en: 'Two' } },
    ]),
    vendor_branches: ok([
      { id: 'b2', vendor_id: 'v2', name: 'Two main' },
      { id: 'b1', vendor_id: 'v1', name: 'One main' },
    ]),
  });
  const stores = await loadVendorStores(client);
  assert.deepEqual(stores.map((entry) => entry.id), ['v2', 'v1']);
  assert.deepEqual(stores.map((entry) => firstBranch(entry)?.id), ['b2', 'b1']);
  // and with nothing chosen it is not the oldest that wins: it is nobody, yet
  assert.equal(actingStore(stores, null), null);
});

test('a store with no active branch is still a store the person works at', async () => {
  const client = fakeClient('u1', {
    vendor_staff: ok([{ vendor_id: 'v1' }]),
    vendors: ok([{ id: 'v1', name: { en: 'S' } }]),
    vendor_branches: ok([]),
  });
  const stores = await loadVendorStores(client);
  assert.equal(stores.length, 1);
  assert.equal(firstBranch(stores[0]), null);
});

test('no vendor_staff row, or no login, is no store at all', async () => {
  assert.deepEqual(await loadVendorStores(fakeClient('u1', { vendor_staff: ok([]) })), []);
  assert.deepEqual(await loadVendorStores(fakeClient(null, {})), []);
});

test('a read error is thrown, not mistaken for no store', async () => {
  const client = fakeClient('u1', { vendor_staff: { data: null, error: { message: 'boom' } } });
  await assert.rejects(() => loadVendorStores(client));
});

test('a stored choice is honoured while it is still one of theirs', () => {
  const stores = [store('v1'), store('v2')];
  assert.equal(actingStore(stores, 'v2'), 'v2');
  assert.equal(actingStore(stores, 'v1'), 'v1');
});

test('a stored choice they have lost is not acted for', () => {
  const stores = [store('v1'), store('v2')];
  // a store they are no longer staff of, and a value that is not a store at all
  assert.equal(actingStore(stores, 'v9'), null);
  assert.equal(actingStore(stores, ''), null);
  // one store left: the single-store rule decides, not the stale value
  assert.equal(actingStore([store('v1')], 'v9'), 'v1');
  assert.equal(actingStore([], 'v1'), null);
});
