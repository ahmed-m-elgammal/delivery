// Turns the menu worker's draft into rows a vendor can fix, and the fixed rows
// into the same ImportProduct the spreadsheet import queues. Nothing here talks
// to the network and nothing is published: confirm queues pending proposals.
import type { ImportProduct } from '../../menu-import/domain/importRows.ts';

export interface ReviewSize {
  /** Size label as printed ("وسط"), empty for a plain item. */
  label: string;
  /** Price in pounds as the vendor reads and types it; empty when none was readable. */
  price: string;
}

export interface ReviewRow {
  id: number;
  nameAr: string;
  nameEn: string;
  category: string;
  sizes: ReviewSize[];
  /** The model doubted something on this line, so the vendor should look. */
  doubt: boolean;
}

export interface PhotoDraft {
  rows: ReviewRow[];
  /** Printed lines the model could not read at all. */
  unreadable: number;
}

type Lang = { ar?: unknown; en?: unknown };
const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null && !Array.isArray(value);
const text = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');
const list = (value: unknown): unknown[] => (Array.isArray(value) ? value : []);

function pounds(piasters: unknown): string {
  if (typeof piasters !== 'number' || !Number.isFinite(piasters) || piasters <= 0) return '';
  const value = piasters / 100;
  return Number.isInteger(value) ? String(value) : value.toFixed(2);
}

/** The first language the menu printed for a label, Arabic first. */
function label(value: unknown): string {
  const lang: Lang = isRecord(value) ? value : {};
  return text(lang.ar) || text(lang.en);
}

export function rowsFromDraft(draft: unknown): PhotoDraft {
  const source = isRecord(draft) ? draft : {};
  const rows: ReviewRow[] = [];
  for (const raw of list(source.items)) {
    if (!isRecord(raw)) continue;
    const name: Lang = isRecord(raw.name) ? raw.name : {};
    const variants = list(raw.variants).filter(isRecord);
    rows.push({
      id: rows.length + 1,
      nameAr: text(name.ar),
      nameEn: text(name.en),
      category: label(raw.category),
      sizes: (variants.length > 0 ? variants : [{}]).map((variant) => ({
        label: label(variant.label),
        price: pounds(variant.price),
      })),
      doubt: raw.needs_review === true,
    });
  }
  // Flagged rows first, once, when the draft is read. A stable sort on entry, so
  // rows keep their place while the vendor edits them and nothing reshuffles.
  const sorted = [...rows.filter((row) => row.doubt), ...rows.filter((row) => !row.doubt)];
  return { rows: sorted, unreadable: list(source.unreadable).length };
}

/** An edit means a person looked at the row, so it is no longer waiting for a check. */
export function checked(row: ReviewRow): ReviewRow {
  return row.doubt ? { ...row, doubt: false } : row;
}

export type RowProblem = 'nameMissing' | 'categoryMissing' | 'priceInvalid' | 'sizeMissing';

/** Whole piasters from typed pounds, or null for anything that is not a price above zero. */
export function piastersFrom(price: string): number | null {
  const cleaned = price.trim().replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace('٫', '.');
  if (!/^\d+(\.\d{1,2})?$/.test(cleaned)) return null;
  const piasters = Math.round(Number(cleaned) * 100);
  return piasters > 0 ? piasters : null;
}

export function problemsOf(row: ReviewRow): RowProblem[] {
  const problems: RowProblem[] = [];
  if (row.nameAr.trim() === '' && row.nameEn.trim() === '') problems.push('nameMissing');
  if (row.category.trim() === '') problems.push('categoryMissing');
  if (row.sizes.some((size) => piastersFrom(size.price) === null)) problems.push('priceInvalid');
  if (row.sizes.length > 1 && row.sizes.some((size) => size.label.trim() === '')) problems.push('sizeMissing');
  return problems;
}

/** Only rows with no problem are queued; the rest stay on screen to be fixed. */
export function productsFrom(rows: ReviewRow[], photoKey: string): ImportProduct[] {
  return rows
    .filter((row) => problemsOf(row).length === 0)
    .map((row) => ({
      nameAr: row.nameAr.trim(),
      nameEn: row.nameEn.trim(),
      category: row.category.trim(),
      // the menu photo this came from, so an admin can check it against the photo
      photoRef: photoKey,
      variants: row.sizes.map((size, index) => ({
        line: row.id * 100 + index,
        size: size.label.trim(),
        pricePiasters: piastersFrom(size.price) ?? 0,
        available: true,
      })),
    }));
}
