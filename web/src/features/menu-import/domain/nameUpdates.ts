// Filling in the Arabic name on items that already exist, from a sheet.
//
// This is the second mode of the menu import, and it shares no classification
// with planSubmission (proposals.ts). That pass skips any row whose name and
// category already answer to a live item, silently, through a bare counter: the
// right answer for a create import, the wrong one for a pass whose whole job is
// to write onto items that exist. Nothing here is sent by this file; it decides,
// the repository writes. See docs/plan-import-arabic-names-v1.md.
import { mapHeader, normalizeText } from './importRows.ts';
import type { LocalizedText } from './proposals.ts';

/** Why a row of a name sheet cannot be used at all, before any matching. */
export type NameSheetError = 'missingEnglish' | 'missingArabic';

export interface NameSheetRow {
  /** Spreadsheet row number, header being row 1, so the vendor can find it. */
  line: number;
  /** The row's cells as typed, so a refused row can be shown back. */
  cells: string[];
  /** The name this row finds its item by. */
  nameEn: string;
  /** The Arabic name this row fills in. */
  nameAr: string;
  errors: NameSheetError[];
}

export interface NameSheetPreview {
  /** False when the header lacks an English or an Arabic name column. */
  headerOk: boolean;
  rows: NameSheetRow[];
  validCount: number;
  errorCount: number;
}

const ARABIC_LETTER = /[\u0600-\u06FF]/;
const isBlank = (row: string[]): boolean => row.every((value) => value === '');

/**
 * Validates a name sheet: every row needs an English name to match on and an
 * Arabic name to fill in. Price and category are not required here - this mode
 * writes a name onto an item that already has everything else.
 */
export function previewNameSheet(sheet: string[][]): NameSheetPreview {
  const headerIndex = sheet.findIndex((row) => !isBlank(row));
  const columns = mapHeader(sheet[headerIndex] ?? []);
  const hasEnglish = columns.nameEn !== undefined || columns.name !== undefined;
  const hasArabic = columns.nameAr !== undefined;
  if (headerIndex < 0 || !hasEnglish || !hasArabic) {
    return { headerOk: false, rows: [], validCount: 0, errorCount: 0 };
  }
  const cell = (row: string[], column: 'name' | 'nameAr' | 'nameEn'): string => {
    const index = columns[column];
    return index === undefined ? '' : (row[index] ?? '').trim();
  };
  const rows = sheet
    .slice(headerIndex + 1)
    .map((row, offset) => ({ row, line: headerIndex + offset + 2 }))
    .filter(({ row }) => !isBlank(row))
    .map(({ row, line }): NameSheetRow => {
      const plain = cell(row, 'name');
      // one name column is read by its letters, exactly as create mode does
      const plainIsArabic = ARABIC_LETTER.test(plain);
      const nameEn = cell(row, 'nameEn') || (plainIsArabic ? '' : plain);
      const nameAr = cell(row, 'nameAr') || (plainIsArabic ? plain : '');
      const errors: NameSheetError[] = [];
      if (nameEn === '') errors.push('missingEnglish');
      if (nameAr === '') errors.push('missingArabic');
      return { line, cells: row, nameEn, nameAr, errors };
    });
  const errorCount = rows.filter((row) => row.errors.length > 0).length;
  return { headerOk: true, rows, validCount: rows.length - errorCount, errorCount };
}

/** A live item as this pass reads it: its id and its two names. */
export interface LiveNameItem {
  id: string;
  name: LocalizedText | null;
}

/**
 * What an update queues: the name and nothing else. Every other key
 * buildProposal would add is presence-triggered in apply_live_item_edit (0169),
 * so a carried null photo_ref would clear the item's picture, a carried
 * is_available would restock a sold-out item, and carried variants without ids
 * would refuse the row with 22023. The English name is carried because 0169:64-66
 * rebuilds the name with jsonb_strip_nulls: an absent en is dropped, not kept.
 */
export interface NameUpdate {
  name: { en: string; ar: string };
}

export function buildNameUpdate(item: LiveNameItem, nameAr: string): NameUpdate {
  return { name: { en: (item.name?.en ?? '').trim(), ar: nameAr.trim() } };
}

export type NameUpdateStatus =
  /** one live item has this English name; its Arabic name will be queued */
  | 'update'
  /** as update, but the item already has an Arabic name and replace was asked for */
  | 'replace'
  /** the item already has an Arabic name, and replace was not asked for */
  | 'hasArabic'
  /** no live item has this English name */
  | 'noMatch'
  /** more than one live item does; nothing is written */
  | 'ambiguous'
  /** an earlier row of this sheet already updates this item */
  | 'alreadyClaimed'
  /** the item already has a proposal waiting, which must not be doubled */
  | 'pendingEdit'
  | 'missingEnglish'
  | 'missingArabic';

/** Statuses that mean the row is not sent, and are shown to the vendor as refusals. */
export const REFUSED: readonly NameUpdateStatus[] = [
  'noMatch',
  'ambiguous',
  'alreadyClaimed',
  'pendingEdit',
  'missingEnglish',
  'missingArabic',
];

export interface NameUpdateRowPlan extends NameSheetRow {
  status: NameUpdateStatus;
  /** The item the row lands on, or null when it lands on nothing. */
  itemId: string | null;
  /** The Arabic name the item carries now, so the screen can show what changes. */
  currentNameAr: string;
}

export interface NameUpdateTarget {
  line: number;
  itemId: string;
  proposed: NameUpdate;
}

export type NameUpdateCounts = Record<NameUpdateStatus, number>;

export interface NameUpdatePlan {
  rows: NameUpdateRowPlan[];
  counts: NameUpdateCounts;
  /** One entry per row that will be queued when the vendor confirms. */
  targets: NameUpdateTarget[];
}

export interface NameUpdateOptions {
  rows: NameSheetRow[];
  /** The shop's live items, as read through the vendor's own session. */
  items: LiveNameItem[];
  /** Items that already have a pending proposal. */
  pendingItemIds: Iterable<string>;
  /** Off by default: the only way an item's existing Arabic name is replaced. */
  replaceExisting?: boolean;
}

const emptyCounts = (): NameUpdateCounts => ({
  update: 0,
  replace: 0,
  hasArabic: 0,
  noMatch: 0,
  ambiguous: 0,
  alreadyClaimed: 0,
  pendingEdit: 0,
  missingEnglish: 0,
  missingArabic: 0,
});

/** The index this pass matches on: one folded English name to the items that answer to it. */
function indexByEnglishName(items: LiveNameItem[]): Map<string, LiveNameItem[]> {
  const index = new Map<string, LiveNameItem[]>();
  for (const item of items) {
    const english = (item.name?.en ?? '').trim();
    if (english === '') continue;
    const key = normalizeText(english);
    const found = index.get(key);
    if (found) found.push(item);
    else index.set(key, [item]);
  }
  return index;
}

/**
 * Classifies every row of a name sheet against the shop's own items.
 *
 * One status per row, and every row that is not an update is named by its line,
 * because a silently skipped update is the failure this mode exists to avoid.
 * The order of the checks is the order the vendor can act on them: a sheet
 * problem first, then whether the name finds exactly one item, then whether that
 * item is already spoken for, then whether it already has an Arabic name.
 */
export function planNameUpdates({
  rows,
  items,
  pendingItemIds,
  replaceExisting = false,
}: NameUpdateOptions): NameUpdatePlan {
  const index = indexByEnglishName(items);
  const pending = new Set(pendingItemIds);
  const claimed = new Set<string>();
  const counts = emptyCounts();
  const planned: NameUpdateRowPlan[] = [];
  const targets: NameUpdateTarget[] = [];

  for (const row of rows) {
    const base = { itemId: null as string | null, currentNameAr: '' };
    if (row.errors.length > 0) {
      const status: NameUpdateStatus = row.errors.includes('missingEnglish') ? 'missingEnglish' : 'missingArabic';
      counts[status] += 1;
      planned.push({ ...row, ...base, status });
      continue;
    }
    const candidates = index.get(normalizeText(row.nameEn)) ?? [];
    if (candidates.length === 0) {
      counts.noMatch += 1;
      planned.push({ ...row, ...base, status: 'noMatch' });
      continue;
    }
    if (candidates.length > 1) {
      counts.ambiguous += 1;
      planned.push({ ...row, ...base, status: 'ambiguous' });
      continue;
    }
    const item = candidates[0] as LiveNameItem;
    const currentNameAr = (item.name?.ar ?? '').trim();
    const found = { itemId: item.id, currentNameAr };
    if (pending.has(item.id)) {
      counts.pendingEdit += 1;
      planned.push({ ...row, ...found, status: 'pendingEdit' });
      continue;
    }
    if (claimed.has(item.id)) {
      counts.alreadyClaimed += 1;
      planned.push({ ...row, ...found, status: 'alreadyClaimed' });
      continue;
    }
    if (currentNameAr !== '' && !replaceExisting) {
      counts.hasArabic += 1;
      planned.push({ ...row, ...found, status: 'hasArabic' });
      continue;
    }
    const status: NameUpdateStatus = currentNameAr === '' ? 'update' : 'replace';
    claimed.add(item.id);
    counts[status] += 1;
    planned.push({ ...row, ...found, status });
    targets.push({ line: row.line, itemId: item.id, proposed: buildNameUpdate(item, row.nameAr) });
  }

  return { rows: planned, counts, targets };
}