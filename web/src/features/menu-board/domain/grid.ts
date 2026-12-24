// The menu as a grid: one column per catalog, the items of that catalog as its
// rows, and the columns the vendor added that have no live category yet.
//
// The screen Ali asked for (24 Dec 2026): items in rows, catalogs as columns,
// add item and add column at the end of the columns, and a click on a column
// opens it alone. Nothing here decides what may be written; it only arranges
// what the reads returned, so a queued proposal shows in the column it names
// before an admin approves it.
import { foldMenuText, type MenuCategory, type MenuItem } from '../../menu/domain/menu.ts';
import type { DraftColumn } from './draftColumns.ts';

/** A new item queued for approval (item_edits with no item yet), as the grid shows it. */
export interface PendingRow {
  editId: string;
  nameAr: string;
  nameEn: string;
  sectionAr: string;
  sectionEn: string;
  /** The price of its first size, in piasters; zero when the proposal carries none. */
  pricePiasters: number;
}

export interface GridColumn {
  /** The column's identity: its category id once it has one, else its draft key. */
  key: string;
  categoryId: string | null;
  nameAr: string;
  nameEn: string;
  items: MenuItem[];
  pending: PendingRow[];
  /** Items this catalog has beyond the rows already read. */
  more: number;
  /** True while no live category stands behind the column. */
  waiting: boolean;
}

export interface MenuGrid {
  columns: GridColumn[];
  /** Items in no catalog, or in one this vendor no longer has. Never dropped. */
  loose: MenuItem[];
  /** Queued new items whose proposal names no catalog at all. */
  loosePending: PendingRow[];
}

export function columnKey(categoryId: string): string {
  return `category:${categoryId}`;
}

function folded(text: string): string {
  return foldMenuText(text);
}

function names(...values: string[]): string[] {
  return values.map(folded).filter((value) => value !== '');
}

/** Whether a queued proposal names this column: the same name in either language. */
export function namesColumn(
  row: { sectionAr: string; sectionEn: string },
  column: { nameAr: string; nameEn: string },
): boolean {
  const rowNames = names(row.sectionAr, row.sectionEn);
  if (rowNames.length === 0) return false;
  const columnNames = new Set(names(column.nameAr, column.nameEn));
  return rowNames.some((name) => columnNames.has(name));
}

function waitingColumn(column: DraftColumn): GridColumn {
  return {
    key: column.key,
    categoryId: null,
    nameAr: column.nameAr,
    nameEn: column.nameEn,
    items: [],
    pending: [],
    more: 0,
    waiting: true,
  };
}

/**
 * Arranges the reads into columns. Order is the vendor's own: live categories in
 * their category order, then the columns that have no category yet in the order
 * they were added. A queued proposal goes into the column whose name it carries,
 * opening a waiting column when that catalog does not exist yet, and a column the
 * vendor added stops being a draft the moment a live category carries its name.
 */
export function planGrid({
  categories,
  items,
  pending,
  drafts,
  more = {},
}: {
  categories: MenuCategory[];
  items: MenuItem[];
  pending: PendingRow[];
  drafts: DraftColumn[];
  more?: Record<string, number>;
}): MenuGrid {
  const columns: GridColumn[] = categories.map((category) => ({
    key: columnKey(category.id),
    categoryId: category.id,
    nameAr: category.nameAr,
    nameEn: category.nameEn,
    items: [],
    pending: [],
    more: more[category.id] ?? 0,
    waiting: false,
  }));

  const byCategory = new Map<string, GridColumn>();
  for (const column of columns) if (column.categoryId !== null) byCategory.set(column.categoryId, column);

  const loose: MenuItem[] = [];
  for (const item of items) {
    const column = item.categoryId === null ? undefined : byCategory.get(item.categoryId);
    if (column) column.items.push(item);
    else loose.push(item);
  }

  // a draft whose name a live category now carries is not shown twice
  const waiting: GridColumn[] = [];
  for (const draft of drafts) {
    if (columns.some((column) => namesColumn({ sectionAr: draft.nameAr, sectionEn: draft.nameEn }, column))) continue;
    waiting.push(waitingColumn(draft));
  }

  const loosePending: PendingRow[] = [];
  for (const row of pending) {
    if (names(row.sectionAr, row.sectionEn).length === 0) {
      loosePending.push(row);
      continue;
    }
    const target = columns.find((column) => namesColumn(row, column)) ?? waiting.find((column) => namesColumn(row, column));
    if (target) {
      target.pending.push(row);
      continue;
    }
    waiting.push({
      key: `draft:${folded(row.sectionAr.trim() !== '' ? row.sectionAr : row.sectionEn)}`,
      categoryId: null,
      nameAr: row.sectionAr,
      nameEn: row.sectionEn,
      items: [],
      pending: [row],
      more: 0,
      waiting: true,
    });
  }

  return { columns: [...columns, ...waiting], loose, loosePending };
}

type Localized = { ar?: unknown; en?: unknown } | null | undefined;

export interface PendingEditRow {
  id: string;
  proposed:
    | {
        name?: Localized;
        category?: Localized;
        variants?: Array<{ price?: unknown }> | null;
      }
    | null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

/** One pending new-item proposal, as PostgREST returns it. */
export function parsePendingRow(row: PendingEditRow): PendingRow {
  const variants = Array.isArray(row.proposed?.variants) ? row.proposed?.variants ?? [] : [];
  const price = Number(variants[0]?.price ?? 0);
  return {
    editId: row.id,
    nameAr: text(row.proposed?.name?.ar),
    nameEn: text(row.proposed?.name?.en),
    sectionAr: text(row.proposed?.category?.ar),
    sectionEn: text(row.proposed?.category?.en),
    pricePiasters: Number.isFinite(price) ? price : 0,
  };
}

/**
 * Whether a column already carries this name, live or waiting. Adding a second
 * one would be accepted and then never shown, because the first match wins.
 */
export function columnExists(
  columns: Array<{ nameAr: string; nameEn: string }>,
  nameAr: string,
  nameEn: string,
): boolean {
  const wanted = { sectionAr: nameAr, sectionEn: nameEn };
  return columns.some((column) => namesColumn(wanted, column));
}

/** The column a key points at, or null when it is gone (approved, or removed). */
export function columnByKey(grid: MenuGrid, key: string | null): GridColumn | null {
  if (key === null) return null;
  return grid.columns.find((column) => column.key === key) ?? null;
}
