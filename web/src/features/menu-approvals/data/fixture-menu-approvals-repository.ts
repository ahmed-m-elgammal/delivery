// Demo build only (no Supabase config): a queue with the shapes the card has to
// render, so the admin screen can be looked at without a database. A configured
// build never reads this file (see ./index.ts).
//
// Three rows, chosen because they are the ones that used to be invisible or
// unreadable: a choices proposal with prices, a choices proposal that clears
// every choice, and one whose option_groups is not a list at all - which must
// read as "could not be read" and must not be approvable.
import { ApprovalError, type PendingEditRow } from '../domain/approvals';
import type { CatalogEditRow } from '../domain/catalogEdits.ts';
import type { MenuApprovalsRepository } from './menu-approvals-repository';

const ROWS: PendingEditRow[] = [
  {
    id: 'demo-choices',
    item_id: 'sh-2',
    submitted_at: '2026-12-12T09:10:00+02:00',
    items: { name: { ar: 'شاورما لحمة', en: 'Beef shawarma' }, item_variants: [{ id: 'sh-2-s', label: { en: 'Medium' }, price: 5500 }] },
    vendors: { id: 'v-demo', name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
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
    vendors: { id: 'v-demo', name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    proposed: { option_groups: [] },
  },
  {
    id: 'demo-unreadable',
    item_id: 'sd-1',
    submitted_at: '2026-12-12T09:30:00+02:00',
    items: { name: { ar: 'أرز', en: 'Rice' }, item_variants: [{ id: 'sd-1-v', label: {}, price: 3000 }] },
    vendors: { id: 'v-demo', name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    // not a list: the card must say it cannot read this rather than show an
    // empty set, which would read as "clears every choice"
    proposed: { option_groups: 'send-it-again' },
  },
  {
    // The row the server refuses, so the run's two numbers can be seen on the
    // demo build: a proposal an older import queued with the sheet's own file
    // name as its picture. approve_item_edit answers 22023 for it (0373), which
    // is 'invalid' here. Before 1 Jan 2027 a run like this counted the refusal
    // as an approval and the bar said "4 of 4".
    id: 'demo-photo-file',
    submitted_at: '2026-12-12T09:35:00+02:00',
    vendors: { id: 'v-demo', name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    proposed: {
      name: { ar: 'شامبو', en: 'Shampoo' },
      category: { ar: 'عناية', en: 'Care' },
      is_available: true,
      photo_ref: 'images/94475.webp',
      variants: [{ label: null, price: 4500, is_available: true }],
    },
  },
];

/** The demo queue's refusals: the ids the server would answer with a code. */
const REFUSED = new Map<string, 'invalid'>([['demo-photo-file', 'invalid']]);

// One queued catalog rename, so the demo shows the shape that is not an item:
// a column the shop wants renamed, with the name customers see today beside it.
const CATALOG_ROWS: CatalogEditRow[] = [
  {
    id: 'demo-catalog-rename',
    category_id: 'cat-grills',
    submitted_at: '2026-12-12T09:40:00+02:00',
    categories: { name: { ar: 'مشاوي', en: 'Grills' } },
    vendors: { id: 'v-demo', name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
    proposed: { name: { ar: 'مشاوي على الفحم', en: 'Charcoal grills' } },
  },
];

export function createFixtureMenuApprovalsRepository(): MenuApprovalsRepository {
  let rows = [...ROWS];
  let renames = [...CATALOG_ROWS];
  return {
    async listPending() {
      const { parseEdit } = await import('../domain/approvals');
      const { parseCatalogEdit } = await import('../domain/catalogEdits');
      // one queue, oldest first, exactly as the real read merges the two tables
      return [...rows.map((row) => parseEdit(row)), ...renames.map(parseCatalogEdit)].sort((a, b) =>
        a.submittedAt.localeCompare(b.submittedAt),
      );
    },
    async approve(target) {
      // the server's refusal, thrown the way the real repository throws it, so a
      // run's counts are the same shape on the demo build as against the project
      const refusal = REFUSED.get(target.id);
      if (refusal) throw new ApprovalError(refusal);
      // a rename and a removal are both catalog proposals, and both live here
      if (target.kind === 'catalog' || target.kind === 'removal') {
        renames = renames.filter((row) => row.id !== target.id);
      } else rows = rows.filter((row) => row.id !== target.id);
    },
    async reject(target) {
      if (target.kind === 'catalog' || target.kind === 'removal') {
        renames = renames.filter((row) => row.id !== target.id);
      } else rows = rows.filter((row) => row.id !== target.id);
    },
  };
}
