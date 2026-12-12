// Demo build only (no Supabase config): a queue with the shapes the card has to
// render, so the admin screen can be looked at without a database. A configured
// build never reads this file (see ./index.ts).
//
// Three rows, chosen because they are the ones that used to be invisible or
// unreadable: a choices proposal with prices, a choices proposal that clears
// every choice, and one whose option_groups is not a list at all - which must
// read as "could not be read" and must not be approvable.
import type { PendingEditRow } from '../domain/approvals';
import type { MenuApprovalsRepository } from './menu-approvals-repository';

const ROWS: PendingEditRow[] = [
  {
    id: 'demo-choices',
    item_id: 'sh-2',
    submitted_at: '2026-12-12T09:10:00+02:00',
    items: { name: { ar: 'شاورما لحمة', en: 'Beef shawarma' }, item_variants: [{ id: 'sh-2-s', label: { en: 'Medium' }, price: 5500 }] },
    vendors: { name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    proposed: {
      option_groups: [
        {
          name: { ar: 'إضافات', en: 'Add-ons' },
          kind: 'extra',
          min_select: 0,
          max_select: 2,
          options: [
            { name: { ar: 'جبنة زيادة', en: 'Extra cheese' }, price: 500, is_available: true },
            { name: { ar: 'طحينة زيادة', en: 'Extra tahini' }, price: 300, is_available: false },
          ],
        },
        {
          name: { ar: 'العيش', en: 'Bread' },
          kind: 'choice',
          min_select: 1,
          max_select: 1,
          options: [
            { name: { ar: 'عيش بلدي', en: 'Baladi bread' }, price: 0, is_available: true },
            { name: { ar: 'عيش صاج', en: 'Saj bread' }, price: 200, is_available: true },
          ],
        },
      ],
    },
  },
  {
    id: 'demo-clears',
    item_id: 'gr-2',
    submitted_at: '2026-12-12T09:20:00+02:00',
    items: { name: { ar: 'مشكل مشاوي', en: 'Mixed grill' }, item_variants: [{ id: 'gr-2-v', label: {}, price: 18000 }] },
    vendors: { name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    proposed: { option_groups: [] },
  },
  {
    id: 'demo-unreadable',
    item_id: 'sd-1',
    submitted_at: '2026-12-12T09:30:00+02:00',
    items: { name: { ar: 'أرز', en: 'Rice' }, item_variants: [{ id: 'sd-1-v', label: {}, price: 3000 }] },
    vendors: { name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    // not a list: the card must say it cannot read this rather than show an
    // empty set, which would read as "clears every choice"
    proposed: { option_groups: 'send-it-again' },
  },
];

export function createFixtureMenuApprovalsRepository(): MenuApprovalsRepository {
  let rows = [...ROWS];
  return {
    async listPending() {
      const { parseEdit } = await import('../domain/approvals');
      return rows.map((row) => parseEdit(row));
    },
    async approve(editId) {
      rows = rows.filter((row) => row.id !== editId);
    },
    async reject(editId) {
      rows = rows.filter((row) => row.id !== editId);
    },
  };
}
