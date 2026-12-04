import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { ApprovalError, failureFor, parseEdit, pick } from '../src/features/menu-approvals/domain/approvals.ts';
import { createSupabaseMenuApprovalsRepository } from '../src/features/menu-approvals/data/menu-approvals-repository.ts';

const ROW = {
  id: 'e1',
  submitted_at: '2026-12-04T01:00:00Z',
  vendors: { name: { en: 'Pizza Corner' } },
  proposed: {
    name: { ar: 'مارجريتا', en: 'Margherita' },
    category: { ar: 'بيتزا' },
    variants: [
      { label: { ar: 'وسط' }, price: 10000, is_available: true },
      { label: null, price: 14000, is_available: false },
    ],
  },
};

test('parseEdit reads the queued proposal, piasters kept as piasters', () => {
  const edit = parseEdit(ROW);
  assert.equal(edit.vendorName.en, 'Pizza Corner');
  assert.deepEqual(edit.variants.map((v) => v.pricePiasters), [10000, 14000]);
  assert.equal(edit.variants[1]?.label, null);
  assert.equal(edit.variants[1]?.available, false);
  assert.equal(pick(edit.name, 'ar'), 'مارجريتا');
  assert.equal(pick(edit.category, 'en'), 'بيتزا');
});

test('parseEdit shows a broken proposal as blanks instead of throwing', () => {
  const edit = parseEdit({ id: 'e2', submitted_at: 'x', proposed: 'junk', vendors: null });
  assert.deepEqual(edit.variants, []);
  assert.equal(pick(edit.name, 'en'), '');
});

test('failureFor maps the function error codes to one reason each', () => {
  assert.equal(failureFor({ code: '42501' }), 'notAllowed');
  assert.equal(failureFor({ code: 'P0001' }), 'gone');
  assert.equal(failureFor({ code: 'P0002' }), 'gone');
  assert.equal(failureFor({ code: '22023' }), 'invalid');
  assert.equal(failureFor({ code: '0A000' }), 'invalid');
  assert.equal(failureFor({ code: 'XX' }), 'failed');
  assert.equal(failureFor({}), 'failed');
});

function fake(opts: { listError?: string; rpcError?: string }, calls: Array<[string, unknown]>) {
  const chain: Record<string, unknown> = {};
  for (const m of ['select', 'eq', 'order']) chain[m] = () => chain;
  chain.then = (resolve: (value: unknown) => void) =>
    resolve(opts.listError ? { data: null, error: { code: opts.listError } } : { data: [ROW], error: null });
  return {
    from: () => chain,
    rpc: async (name: string, args: unknown) => {
      calls.push([name, args]);
      return { error: opts.rpcError ? { code: opts.rpcError } : null };
    },
  } as unknown as SupabaseClient;
}

test('the repository lists pending edits and calls the admin functions by edit id', async () => {
  const calls: Array<[string, unknown]> = [];
  const repo = createSupabaseMenuApprovalsRepository(fake({}, calls));
  assert.equal((await repo.listPending()).length, 1);
  await repo.approve('e1');
  await repo.reject('e1');
  assert.deepEqual(calls, [
    ['approve_item_edit', { p_edit_id: 'e1' }],
    ['reject_item_edit', { p_edit_id: 'e1' }],
  ]);
});

test('a non-admin gets notAllowed and a list error is reported, not swallowed', async () => {
  const repo = createSupabaseMenuApprovalsRepository(fake({ rpcError: '42501', listError: '42501' }, []));
  await assert.rejects(repo.approve('e1'), (e) => e instanceof ApprovalError && e.code === 'notAllowed');
  await assert.rejects(repo.listPending(), (e) => e instanceof ApprovalError && e.code === 'notAllowed');
});

test('a photo-import proposal exposes its menu photo key; a spreadsheet file name does not', () => {
  const row = (photo: unknown) => ({ id: 'e', submitted_at: 'x', proposed: { name: { ar: 'س' }, photo_ref: photo } });
  assert.equal(parseEdit(row('menus/v/p.jpg')).photoKey, 'menus/v/p.jpg');
  assert.equal(parseEdit(row('pizza.jpg')).photoKey, null);
  assert.equal(parseEdit(row(null)).photoKey, null);
});

test('a live edit reads the item name and old and new prices from the joined rows', () => {
  const edit = parseEdit({
    id: 'e3',
    item_id: 'i1',
    submitted_at: 'x',
    vendors: { name: { en: 'Pizza Corner' } },
    items: { name: { en: 'Kebab' }, item_variants: [{ id: 'v1', label: { en: 'Half' }, price: 7000 }] },
    proposed: { variants: [{ id: 'v1', price: 7500 }, { id: 'gone', price: 1 }], is_available: false },
  });
  assert.equal(edit.kind, 'change');
  assert.equal(pick(edit.name, 'en'), 'Kebab');
  assert.deepEqual(edit.changes[0], { label: { en: 'Half' }, oldPricePiasters: 7000, newPricePiasters: 7500, available: null });
  assert.equal(edit.changes[1]?.oldPricePiasters, null);
  assert.equal(edit.changes[2]?.available, false);
});

test('a new item stays a new item', () => {
  assert.equal(parseEdit(ROW).kind, 'new');
  assert.deepEqual(parseEdit(ROW).changes, []);
});
