// A column the vendor added that has no live category behind it yet.
//
// The database has no way for a vendor to create a category: categories are
// select-only for them (0022_catalog_visibility), and a section comes into
// existence as a side effect of an admin approving an item proposal that names
// it (0032_approve_item_edit). So "add a column" cannot write a row. What it can
// do is remember the column in this browser until the first item queued in it is
// approved, and say so on the screen. Nothing here is a permission and nothing
// here is a menu: it is the vendor's own note to themselves, kept per store.
import { foldMenuText } from '../../menu/domain/menu.ts';

export interface DraftColumn {
  /** Stable key for the column while it has no category id. */
  key: string;
  nameAr: string;
  nameEn: string;
}

export type DraftProblem = 'nameMissing' | 'duplicate';

const STORAGE_KEY = 'marketak.menuDraftColumns';

/** The key a draft column is held under: its name, folded the way the database folds it. */
export function draftKey(nameAr: string, nameEn: string): string {
  const name = nameAr.trim() !== '' ? nameAr : nameEn;
  return `draft:${foldMenuText(name)}`;
}

function parse(entry: unknown): DraftColumn | null {
  if (typeof entry !== 'object' || entry === null) return null;
  const row = entry as { nameAr?: unknown; nameEn?: unknown };
  const nameAr = typeof row.nameAr === 'string' ? row.nameAr.trim() : '';
  const nameEn = typeof row.nameEn === 'string' ? row.nameEn.trim() : '';
  if (nameAr === '' && nameEn === '') return null;
  return { key: draftKey(nameAr, nameEn), nameAr, nameEn };
}

/** The columns this store added, as the browser remembers them. */
export function readDraftColumns(vendorId: string | null): DraftColumn[] {
  if (vendorId === null || typeof window === 'undefined') return [];
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (raw === null) return [];
    const all = JSON.parse(raw) as Record<string, unknown>;
    const rows = all[vendorId];
    if (!Array.isArray(rows)) return [];
    const seen = new Set<string>();
    const columns: DraftColumn[] = [];
    for (const entry of rows) {
      const column = parse(entry);
      if (column === null || seen.has(column.key)) continue;
      seen.add(column.key);
      columns.push(column);
    }
    return columns;
  } catch {
    return [];
  }
}

/** Keeps the columns for this store; every other store's list is left alone. */
export function writeDraftColumns(vendorId: string, columns: DraftColumn[]): void {
  if (typeof window === 'undefined') return;
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    const all = raw === null ? {} : (JSON.parse(raw) as Record<string, unknown>);
    all[vendorId] = columns.map((column) => ({ nameAr: column.nameAr, nameEn: column.nameEn }));
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(all));
  } catch {
    // a browser with storage turned off still works for this visit
  }
}

/**
 * Adds one column. A name in either language is enough; the same name twice is
 * refused, because two columns called the same thing would never be told apart
 * once an admin approves the first one.
 */
export function withDraftColumn(
  columns: DraftColumn[],
  nameAr: string,
  nameEn: string,
): { columns: DraftColumn[]; problem: DraftProblem | null; added: DraftColumn | null } {
  const ar = nameAr.trim();
  const en = nameEn.trim();
  if (ar === '' && en === '') return { columns, problem: 'nameMissing', added: null };
  const key = draftKey(ar, en);
  if (columns.some((column) => column.key === key)) return { columns, problem: 'duplicate', added: null };
  const added: DraftColumn = { key, nameAr: ar, nameEn: en };
  return { columns: [...columns, added], problem: null, added };
}

function foldedNames(nameAr: string, nameEn: string): string[] {
  return [nameAr, nameEn].map(foldMenuText).filter((name) => name !== '');
}

/**
 * Drops the columns a live category now covers, so a column never shows twice.
 *
 * The comparison folds both languages against both, the way a queued proposal is
 * matched to a column: an English-only draft is the same column as a live
 * category whose Arabic name it carries, and comparing only the one name a draft
 * was keyed on would let that draft come back as an empty column the day the
 * category is archived.
 */
export function withoutLiveColumns(
  columns: DraftColumn[],
  live: Array<{ nameAr: string; nameEn: string }>,
): DraftColumn[] {
  const liveNames = live.map((category) => new Set(foldedNames(category.nameAr, category.nameEn)));
  return columns.filter((column) => {
    const names = foldedNames(column.nameAr, column.nameEn);
    return !liveNames.some((set) => names.some((name) => set.has(name)));
  });
}
