import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import { previewImport } from '../src/features/menu-import/domain/importRows.ts';
import { buildProposal, itemKeys, localize, planSubmission } from '../src/features/menu-import/domain/proposals.ts';
import {
  ImportWriteError,
  createSupabaseMenuImportRepository,
} from '../src/features/menu-import/data/menu-import-repository.ts';
import { setActingStoreId } from '../src/features/session/data/acting-store.ts';

const SHEET = [
  'name_ar,name_en,category,size,price,in_stock',
  'مارجريتا,Margherita,بيتزا,وسط,100,',
  'مارجريتا,Margherita,بيتزا,كبير,140,',
  'كولا,,مشروبات,,15,no',
].join('\n');
const products = () => previewImport(parseDelimited(SHEET)).products;

test('localize puts Arabic text under ar and everything else under en', () => {
  assert.deepEqual(localize(' وسط '), { ar: 'وسط' });
  assert.deepEqual(localize('Large'), { en: 'Large' });
  assert.deepEqual(localize('  '), {});
});

test('a proposal carries piasters, one variant per size and a null label for a plain item', () => {
  const [pizza, cola] = products().map(buildProposal);
  assert.deepEqual(pizza?.name, { ar: 'مارجريتا', en: 'Margherita' });
  assert.deepEqual(pizza?.variants.map((v) => v.price), [10000, 14000]);
  assert.deepEqual(pizza?.variants.map((v) => v.label), [{ ar: 'وسط' }, { ar: 'كبير' }]);
  assert.equal(cola?.variants[0]?.label, null);
  assert.equal(cola?.is_available, false);
});

test('the double-submit guard leaves out an item already queued or live', () => {
  const plan = planSubmission(products(), ['margherita|بيتزا']);
  assert.equal(plan.alreadyThere, 1);
  assert.equal(plan.toSend.length, 1);
  assert.deepEqual(planSubmission(products(), []).toSend.length, 2);
});

test('the double-submit guard folds Arabic letter variants and tashkeel', () => {
  // سلطة and سلطه are the same item to a reader, so they must be the same key
  assert.deepEqual(itemKeys({ ar: 'سلطة' }, { ar: 'مشروبات' }), itemKeys({ ar: 'سلطه' }, { ar: 'مشروبات' }));
  // an alef variant, a fatha and a tatweel all fold into the sheet's spelling
  const variant = itemKeys({ ar: 'مَـأرجريتا' }, { ar: 'بيتزا' });
  assert.deepEqual(variant, itemKeys({ ar: 'مارجريتا' }, { ar: 'بيتزا' }));
  const plan = planSubmission(products(), variant);
  assert.equal(plan.alreadyThere, 1);
  assert.equal(plan.toSend.length, 1);
});

type Call = { table: string; op: string; arg?: unknown };

function fakeClient(opts: { user?: boolean; staff?: unknown[]; pending?: unknown[]; live?: unknown[]; insertError?: boolean }, calls: Call[]) {
  const reply = (table: string) => {
    const chain: Record<string, unknown> = {};
    let from = 0;
    let to = Number.MAX_SAFE_INTEGER;
    const rowsOf = () => {
      if (table === 'vendor_staff') return opts.staff ?? [];
      if (table === 'item_edits') return opts.pending ?? [];
      return opts.live ?? [];
    };
    // pages like PostgREST does, so the repository's paging loop terminates
    const result = () => ({ data: rowsOf().slice(from, to + 1), error: null });
    for (const m of ['select', 'eq', 'is', 'limit', 'order']) {
      chain[m] = (...args: unknown[]) => {
        calls.push({ table, op: m, arg: args.length > 1 ? args : args[0] });
        return chain;
      };
    }
    chain.range = (start: number, end: number) => {
      calls.push({ table, op: 'range', arg: [start, end] });
      from = start;
      to = end;
      return chain;
    };
    chain.then = (resolve: (value: unknown) => void) => resolve(result());
    chain.insert = (rows: unknown) => {
      calls.push({ table, op: 'insert', arg: rows });
      return Promise.resolve({ error: opts.insertError ? { message: 'x' } : null });
    };
    return chain;
  };
  return {
    auth: {
      async getSession() {
        return { data: { session: opts.user === false ? null : { user: { id: 'u1' } } } };
      },
    },
    from: (table: string) => reply(table),
  } as unknown as SupabaseClient;
}

test('submit writes one pending row per item in a single insert on the vendor session', async () => {
  const calls: Call[] = [];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }] }, calls));
  const result = await repo.submit(products());
  assert.deepEqual(result, { sent: 2, alreadyThere: 0 });
  const inserts = calls.filter((c) => c.op === 'insert');
  assert.equal(inserts.length, 1);
  const rows = inserts[0]?.arg as Array<Record<string, unknown>>;
  assert.equal(rows.length, 2);
  assert.ok(rows.every((r) => r.status === 'pending' && r.vendor_id === 'v1' && r.submitted_by === 'u1' && r.item_id === null));
});

test('submit skips items already pending and writes nothing when all are there', async () => {
  const calls: Call[] = [];
  const pending = products().map((p) => ({ proposed: buildProposal(p) }));
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], pending }, calls));
  assert.deepEqual(await repo.submit(products()), { sent: 0, alreadyThere: 2 });
  assert.equal(calls.filter((c) => c.op === 'insert').length, 0);
});

test('submit skips items that are live under their category', async () => {
  const live = [{ name: { ar: 'كولا' }, categories: { name: { ar: 'مشروبات' } } }];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], live }, []));
  assert.deepEqual(await repo.submit(products()), { sent: 1, alreadyThere: 1 });
});

test('submit filters the staff row by user and asks rather than guessing between two stores', async () => {
  const calls: Call[] = [];
  setActingStoreId(null);
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }, { vendor_id: 'v2' }] }, calls));
  await assert.rejects(
    () => repo.submit(products()),
    (error: unknown) => error instanceof ImportWriteError && error.code === 'chooseStore',
  );
  assert.equal(calls.filter((c) => c.op === 'insert').length, 0);
  assert.deepEqual(
    calls.filter((c) => c.table === 'vendor_staff' && c.op === 'eq'),
    [{ table: 'vendor_staff', op: 'eq', arg: ['user_id', 'u1'] }],
  );
});

test('submit fails with a code and writes nothing: no session, no vendor, insert error', async () => {
  const code = async (opts: Parameters<typeof fakeClient>[0]) => {
    const calls: Call[] = [];
    try {
      await createSupabaseMenuImportRepository(fakeClient(opts, calls)).submit(products());
    } catch (error) {
      return { code: error instanceof ImportWriteError ? error.code : 'other', calls };
    }
    return { code: 'none', calls };
  };
  assert.equal((await code({ user: false })).code, 'noSession');
  assert.equal((await code({ staff: [] })).code, 'noVendor');
  assert.equal((await code({ staff: [{ vendor_id: 'v1' }], insertError: true })).code, 'failed');
});

test('the store the dashboard is acting for is the store the sheet is queued on', async () => {
  const calls: Call[] = [];
  const staff = [{ vendor_id: 'v1' }, { vendor_id: 'v2' }];
  try {
    setActingStoreId('v2');
    const repo = createSupabaseMenuImportRepository(fakeClient({ staff }, calls));
    await repo.submit(products());
    const inserted = calls.filter((c) => c.op === 'insert');
    assert.equal(inserted.length, 1);
    const rows = inserted[0].arg as Array<{ vendor_id: string }>;
    assert.deepEqual([...new Set(rows.map((row) => row.vendor_id))], ['v2']);
  } finally {
    setActingStoreId(null);
  }
});

test('a store the login is not staff of is refused, never written to', async () => {
  const calls: Call[] = [];
  try {
    setActingStoreId('v9');
    const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }] }, calls));
    await assert.rejects(
      () => repo.submit(products()),
      (error: unknown) => error instanceof ImportWriteError && error.code === 'notYourStore',
    );
    assert.equal(calls.filter((c) => c.op === 'insert').length, 0);
  } finally {
    setActingStoreId(null);
  }
});
