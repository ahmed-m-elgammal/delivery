import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import { previewImport } from '../src/features/menu-import/domain/importRows.ts';
import { planSubmission } from '../src/features/menu-import/domain/proposals.ts';
import {
  buildNameUpdate,
  planNameUpdates,
  previewNameSheet,
  REFUSED,
  type LiveNameItem,
} from '../src/features/menu-import/domain/nameUpdates.ts';
import {
  ImportWriteError,
  createSupabaseMenuImportRepository,
} from '../src/features/menu-import/data/menu-import-repository.ts';
import { setActingStoreId } from '../src/features/session/data/acting-store.ts';

const SHEET = ['name_en,name_ar', 'Panadol,بنادول', 'Vitamin C,فيتامين سي', 'Nope,لا شئ'].join('\n');
const rows = () => previewNameSheet(parseDelimited(SHEET)).rows;

const items: LiveNameItem[] = [
  { id: 'i1', name: { en: 'Panadol', ar: '' } },
  { id: 'i2', name: { en: 'Vitamin C', ar: 'فيتامين سي' } },
  { id: 'i3', name: { en: 'Panadol', ar: '' } },
];

test('a name sheet needs an English and an Arabic column, and no price or category', () => {
  assert.equal(previewNameSheet(parseDelimited(SHEET)).headerOk, true);
  assert.equal(previewNameSheet(parseDelimited('name_ar\nبنادول')).headerOk, false);
  assert.equal(previewNameSheet(parseDelimited('name_en\nPanadol')).headerOk, false);
});

test('a row without one of the two names is refused by name, not sent', () => {
  const preview = previewNameSheet(parseDelimited(['name_en,name_ar', 'Panadol,', ',بنادول'].join('\n')));
  assert.deepEqual(preview.rows.map((row) => row.errors), [['missingArabic'], ['missingEnglish']]);
  assert.equal(preview.errorCount, 2);
  const plan = planNameUpdates({ rows: preview.rows, items, pendingItemIds: [] });
  assert.equal(plan.counts.missingArabic, 1);
  assert.equal(plan.counts.missingEnglish, 1);
  assert.equal(plan.targets.length, 0);
});

test('an update carries exactly {"name": {en, ar}} and no other key', () => {
  const update = buildNameUpdate({ id: 'i1', name: { en: 'Panadol', ar: '' } }, 'بنادول');
  // the key set, not the values: every other key buildProposal emits is
  // presence-triggered in apply_live_item_edit (0169) and would restock the item,
  // clear its picture, or refuse it for variants without ids
  assert.deepEqual(Object.keys(update), ['name']);
  assert.deepEqual(Object.keys(update.name), ['en', 'ar']);
  assert.deepEqual(update, { name: { en: 'Panadol', ar: 'بنادول' } });
});

test('one live item with that English name is an update, and the live English name travels with it', () => {
  const plan = planNameUpdates({ rows: rows().slice(0, 1), items: [items[0] as LiveNameItem], pendingItemIds: [] });
  assert.equal(plan.counts.update, 1);
  assert.deepEqual(plan.targets, [{ line: 2, itemId: 'i1', proposed: { name: { en: 'Panadol', ar: 'بنادول' } } }]);
});

test('no item, and more than one item, are both refused by line', () => {
  const plan = planNameUpdates({ rows: rows(), items, pendingItemIds: [] });
  assert.equal(plan.counts.noMatch, 1);
  assert.equal(plan.counts.ambiguous, 1);
  const refused = plan.rows.filter((row) => REFUSED.includes(row.status));
  assert.deepEqual(
    refused.map((row) => [row.line, row.status]),
    [
      [2, 'ambiguous'],
      [4, 'noMatch'],
    ],
  );
  assert.equal(plan.targets.length, 0);
});

test('an item that already has an Arabic name is skipped, and replaced only when asked', () => {
  const row = rows().slice(1, 2);
  const skipped = planNameUpdates({ rows: row, items, pendingItemIds: [] });
  assert.equal(skipped.counts.hasArabic, 1);
  assert.equal(skipped.targets.length, 0);

  const replaced = planNameUpdates({ rows: row, items, pendingItemIds: [], replaceExisting: true });
  assert.equal(replaced.counts.replace, 1);
  assert.deepEqual(replaced.targets[0]?.proposed, { name: { en: 'Vitamin C', ar: 'فيتامين سي' } });
});

test('a second row for the same item is refused rather than queued twice', () => {
  const sheet = ['name_en,name_ar', 'Panadol,بنادول', 'Panadol,بنادول تاني'].join('\n');
  const plan = planNameUpdates({ rows: previewNameSheet(parseDelimited(sheet)).rows, items: [items[0] as LiveNameItem], pendingItemIds: [] });
  assert.equal(plan.counts.update, 1);
  assert.equal(plan.counts.alreadyClaimed, 1);
  assert.equal(plan.targets.length, 1);
});

test('an item with a pending proposal is left alone: a second pending edit fails the whole insert', () => {
  const plan = planNameUpdates({ rows: rows().slice(0, 1), items: [items[0] as LiveNameItem], pendingItemIds: ['i1'] });
  assert.equal(plan.counts.pendingEdit, 1);
  assert.equal(plan.targets.length, 0);
});

test('matching folds case and spacing, as the create guard does', () => {
  const sheet = ['name_en,name_ar', '  panadol ,بنادول'].join('\n');
  const plan = planNameUpdates({ rows: previewNameSheet(parseDelimited(sheet)).rows, items: [items[0] as LiveNameItem], pendingItemIds: [] });
  assert.equal(plan.counts.update, 1);
});

type Call = { table: string; op: string; arg?: unknown };

function fakeClient(opts: { staff?: unknown[]; live?: unknown[]; pending?: unknown[]; insertError?: boolean }, calls: Call[]) {
  const reply = (table: string, columns: string) => {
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
        if (m === 'select') return reply(table, String(args[0] ?? ''));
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
    void columns;
    return chain;
  };
  return {
    auth: {
      async getSession() {
        return { data: { session: { user: { id: 'u1' } } } };
      },
    },
    from: (table: string) => reply(table, ''),
  } as unknown as SupabaseClient;
}

test('submitNameUpdates writes one pending edit per update, with the item id set, in one insert', async () => {
  const calls: Call[] = [];
  const live = [
    { id: 'i1', name: { en: 'Panadol', ar: '' } },
    { id: 'i2', name: { en: 'Vitamin C', ar: 'فيتامين سي' } },
  ];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], live }, calls));
  const result = await repo.submitNameUpdates(rows(), false);
  assert.equal(result.sent, 1);
  assert.equal(result.plan.counts.hasArabic, 1);
  const inserts = calls.filter((call) => call.op === 'insert');
  assert.equal(inserts.length, 1);
  assert.deepEqual(inserts[0]?.arg, [
    {
      vendor_id: 'v1',
      item_id: 'i1',
      proposed: { name: { en: 'Panadol', ar: 'بنادول' } },
      status: 'pending',
      submitted_by: 'u1',
    },
  ]);
});

test('submitNameUpdates writes nothing when every row is refused', async () => {
  const calls: Call[] = [];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], live: [] }, calls));
  const result = await repo.submitNameUpdates(rows(), false);
  assert.equal(result.sent, 0);
  assert.equal(result.plan.counts.noMatch, 3);
  assert.equal(calls.filter((call) => call.op === 'insert').length, 0);
});

test('planNameUpdates reads the shop and the queue through the vendor session and writes nothing', async () => {
  const calls: Call[] = [];
  const live = [{ id: 'i1', name: { en: 'Panadol', ar: '' } }];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], live, pending: [{ item_id: 'i9' }] }, calls));
  const plan = await repo.planNameUpdates(rows().slice(0, 1), false);
  assert.equal(plan.counts.update, 1);
  assert.equal(calls.filter((call) => call.op === 'insert').length, 0);
  assert.deepEqual(calls.filter((call) => call.table === 'vendor_staff' && call.op === 'eq'), [
    { table: 'vendor_staff', op: 'eq', arg: ['user_id', 'u1'] },
  ]);
});

test('a name sheet on a store the login is not staff of is refused, never written to', async () => {
  const calls: Call[] = [];
  try {
    setActingStoreId('v9');
    const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }] }, calls));
    await assert.rejects(
      () => repo.submitNameUpdates(rows(), false),
      (error: unknown) => error instanceof ImportWriteError && error.code === 'notYourStore',
    );
    assert.equal(calls.filter((call) => call.op === 'insert').length, 0);
  } finally {
    setActingStoreId(null);
  }
});

test('the create import is unchanged when no mode is asked for', () => {
  // the default must not move: same sheet, same two items, same skip
  const products = previewImport(parseDelimited(['name_ar,name_en,category,price', 'مارجريتا,Margherita,بيتزا,100'].join('\n'))).products;
  assert.deepEqual(planSubmission(products, []), { toSend: [planSubmission(products, []).toSend[0]], alreadyThere: 0 });
  const skipped = planSubmission(products, ['margherita|بيتزا']);
  assert.equal(skipped.toSend.length, 0);
  assert.equal(skipped.alreadyThere, 1);
  // and a create proposal still carries its photo, stock and variants
  const proposal = planSubmission(products, []).toSend[0];
  assert.deepEqual(Object.keys(proposal ?? {}).sort(), ['category', 'is_available', 'name', 'photo_ref', 'variants']);
});

test('a shop bigger than one page is read whole, so an item past the cap still matches', async () => {
  // PostgREST answers a bare select with at most the project's max-rows (1000 by
  // default). This shop has 4,147 items, so a read that stopped at the cap would
  // call every row past it "no item has this name".
  const live = Array.from({ length: 1500 }, (_, index) => ({ id: `i${index}`, name: { en: `Item ${index}`, ar: '' } }));
  const calls: Call[] = [];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], live }, calls));
  const sheet = previewNameSheet(parseDelimited(['name_en,name_ar', 'Item 1200,صنف'].join('\n')));
  const result = await repo.submitNameUpdates(sheet.rows, false);
  assert.equal(result.sent, 1);
  assert.equal(calls.filter((call) => call.table === 'items' && call.op === 'range').length, 2);
});

test('a create import still sees a live item past the first page', async () => {
  const live = Array.from({ length: 1200 }, (_, index) => ({
    name: { ar: `صنف ${index}` },
    categories: { name: { ar: 'قسم' } },
  }));
  live[1100] = { name: { ar: 'كولا' }, categories: { name: { ar: 'مشروبات' } } };
  const calls: Call[] = [];
  const repo = createSupabaseMenuImportRepository(fakeClient({ staff: [{ vendor_id: 'v1' }], live }, calls));
  const products = previewImport(
    parseDelimited(['name_ar,name_en,category,price', 'كولا,,مشروبات,15'].join('\n')),
  ).products;
  const result = await repo.submit(products);
  assert.deepEqual(result, { sent: 0, alreadyThere: 1 });
  assert.equal(calls.filter((call) => call.op === 'insert').length, 0);
});