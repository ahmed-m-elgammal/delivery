// A queued change to a whole catalog, as the admin reads it. It lives in its own
// table and its own shape (0320): a row in item_edits with no item means a NEW
// ITEM, so a catalog change queued there would be applied as an item or refused
// as a malformed one. A removal (0336) is the same shape with `remove: true`.
import type { CatalogRename, PendingEdit } from './approvals.ts';
import { text } from './localized.ts';

export type { CatalogRename } from './approvals.ts';

/** One pending category_edits row, as PostgREST returns it. */
export interface CatalogEditRow {
  id: string;
  /** Null on an approved removal: the section it named has been deleted (0336). */
  category_id: string | null;
  proposed: unknown;
  submitted_at: string;
  vendors?: { id?: unknown; name?: unknown } | { id?: unknown; name?: unknown }[] | null;
  categories?: { name?: unknown } | { name?: unknown }[] | null;
}

/**
 * A queued catalog change, in the same shape the queue uses for everything else
 * so the table and the sheet draw it without a second vocabulary. `name` is the
 * proposed name (the section's name, for a removal) and `category` the name it
 * replaces; the `catalog` field is what says, without inference, that this row
 * is about a catalog and not an item.
 */
export function parseCatalogEdit(row: CatalogEditRow): PendingEdit {
  const proposed = (typeof row.proposed === 'object' && row.proposed !== null ? row.proposed : {}) as Record<string, unknown>;
  const vendor = Array.isArray(row.vendors) ? row.vendors[0] : row.vendors;
  const category = Array.isArray(row.categories) ? row.categories[0] : row.categories;
  const from = text(category?.name);
  const to = text(proposed.name);
  // 0336: a removal is a catalog proposal too, and it is never a rename with an
  // empty name. `proposed.name` on a removal is the section as it was when the
  // vendor asked, which is what the queue prints; the row's own category_id is
  // null once the section is gone, so the id travels inside the proposal.
  if (proposed.remove === true) {
    const id =
      typeof row.category_id === 'string'
        ? row.category_id
        : typeof proposed.category_id === 'string'
          ? proposed.category_id
          : '';
    return {
      id: row.id,
      kind: 'removal',
      catalog: { categoryId: id, from: to, to: {} },
      changes: [],
      renameTo: null,
      moveToCategory: null,
      archive: false,
      preparation: null,
      optionGroups: null,
      optionsProblem: null,
      vendorId: typeof vendor?.id === 'string' ? vendor.id : '',
      vendorName: text(vendor?.name),
      name: to,
      category: {},
      submittedAt: row.submitted_at,
      photoKey: null,
      variants: [],
    };
  }
  return {
    id: row.id,
    kind: 'catalog',
    // a rename always has its section: the key is `on delete set null` and a
    // rename row dies with the section it names, so null here is not reachable
    catalog: { categoryId: row.category_id ?? '', from, to },
    changes: [],
    renameTo: null,
    moveToCategory: null,
    archive: false,
    preparation: null,
    optionGroups: null,
    optionsProblem: null,
    vendorId: typeof vendor?.id === 'string' ? vendor.id : '',
    vendorName: text(vendor?.name),
    name: to,
    category: from,
    submittedAt: row.submitted_at,
    photoKey: null,
    variants: [],
  };
}
