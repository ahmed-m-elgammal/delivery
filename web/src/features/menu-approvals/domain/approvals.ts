// A pending menu proposal as the admin reads it. The proposed jsonb is what
// the vendor import queued (see menu-import/domain/proposals.ts); anything
// missing or odd in it shows as blank, never as a thrown error, so one bad row
// cannot hide the rest of the queue.
import { text, type LocalizedText } from './localized.ts';

export type { LocalizedText } from './localized.ts';

export interface PendingVariant {
  label: LocalizedText | null;
  pricePiasters: number;
  available: boolean;
}

/** One size of a live item whose price or stock the vendor wants to change. */
export interface LiveChange {
  label: LocalizedText | null;
  /** Live price now, or null when the size is gone or unreadable. */
  oldPricePiasters: number | null;
  /** Proposed price, or null when only stock changes. */
  newPricePiasters: number | null;
  /** Proposed in-stock value, or null when it does not change. */
  available: boolean | null;
}

/**
 * A group an item's choices proposal adds. Options carry prices, so the queue
 * has to show them before anyone approves: an approval publishes them, and a
 * proposal read only as "name, variants, availability" would go through blind
 * (0169 applies option_groups in the same live edit as a price).
 */
export interface PendingOption {
  name: LocalizedText;
  /** The add-on this option costs, in piasters. */
  pricePiasters: number;
  available: boolean;
}

export interface PendingOptionGroup {
  name: LocalizedText;
  kind: 'choice' | 'extra';
  minSelect: number;
  maxSelect: number | null;
  options: PendingOption[];
}

/**
 * A proposed rename of a catalog (0320). It lives in its own table and its own
 * shape: a row in item_edits with no item means a NEW ITEM, so a catalog rename
 * queued there would be applied as an item or refused as a malformed one.
 */
export interface CatalogRename {
  categoryId: string;
  /** The name customers see now. */
  from: LocalizedText;
  /** The name the vendor proposes. */
  to: LocalizedText;
}

export interface PendingEdit {
  id: string;
  /**
   * new: an item the vendor wants added. change: an edit of a live item (0052).
   * catalog: a rename of a whole catalog (0320), which carries no item at all.
   * removal: a request to remove an empty catalog (0336), also no item.
   */
  kind: 'new' | 'change' | 'catalog' | 'removal';
  /**
   * The catalog change this proposal is, or null when it is about an item. A
   * removal carries the section it would delete in `from` and nothing in `to`.
   */
  catalog: CatalogRename | null;
  changes: LiveChange[];
  /** New name proposed for a live item, or null. */
  renameTo: LocalizedText | null;
  /** Name of the category a live item is proposed to move to, or null. */
  moveToCategory: LocalizedText | null;
  /** The vendor asks to remove the item from the menu (an archive, never a delete). */
  archive: boolean;
  /** The preparation switch the vendor proposes, or null when the edit does not touch it. */
  preparation: boolean | null;
  /**
   * The choices the proposal would leave the item with, or null when it does
   * not touch them. An empty array means "this item has no choices", which
   * unlinks every group it has (0168 replaces the set).
   */
  optionGroups: PendingOptionGroup[] | null;
  /**
   * Why the proposed choices cannot be approved as read, or null when they can:
   * a proposal whose option_groups is not a list, or a group with no name or no
   * options, would fail at 0168 after the admin had already approved it.
   */
  optionsProblem?: 'unreadable' | 'incomplete' | null;
  vendorId: string;
  vendorName: LocalizedText;
  name: LocalizedText;
  category: LocalizedText;
  variants: PendingVariant[];
  /** R2 key of the menu photo this came from (photo import), or null. */
  photoKey: string | null;
  submittedAt: string;
}

export type ApprovalFailure = 'notAllowed' | 'gone' | 'invalid' | 'hasItems' | 'failed';

export class ApprovalError extends Error {
  readonly code: ApprovalFailure;
  constructor(code: ApprovalFailure) {
    super(code);
    this.code = code;
  }
}

/** The text in the reader's language, falling back to the other one. */
export function pick(value: LocalizedText | null, locale: 'ar' | 'en'): string {
  if (!value) return '';
  return (locale === 'ar' ? value.ar || value.en : value.en || value.ar) ?? '';
}

/**
 * True when the text is found in the item, the store, or a category the edit
 * names, in either language: the queue is read to answer "what is waiting from
 * this store" or "where is this dish".
 */
export function matchesApprovalQuery(edit: PendingEdit, query: string): boolean {
  const needle = query.trim().toLowerCase();
  if (needle === '') return true;
  const texts = [edit.name, edit.vendorName, edit.category, edit.renameTo, edit.moveToCategory]
    .flatMap((value) => (value === null ? [] : [value.en ?? '', value.ar ?? '']));
  // a size name is how an admin finds a menu line ("large", "family"), and its
  // price is worth matching when the phone says the number
  for (const variant of edit.variants) {
    texts.push(variant.label?.en ?? '', variant.label?.ar ?? '', String(variant.pricePiasters / 100));
  }
  for (const group of edit.optionGroups ?? []) {
    texts.push(group.name.en ?? '', group.name.ar ?? '');
    for (const option of group.options) {
      texts.push(option.name.en ?? '', option.name.ar ?? '', String(option.pricePiasters / 100));
    }
  }
  for (const change of edit.changes) {
    texts.push(change.label?.en ?? '', change.label?.ar ?? '');
    if (change.newPricePiasters !== null) texts.push(String(change.newPricePiasters / 100));
  }
  return texts.some((text) => text.toLowerCase().includes(needle));
}

export interface LiveItemRow {
  name?: unknown;
  item_variants?: Array<{ id: string; label?: unknown; price?: unknown }> | null;
}

export interface PendingEditRow {
  id: string;
  proposed: unknown;
  submitted_at: string;
  item_id?: string | null;
  items?: LiveItemRow | LiveItemRow[] | null;
  vendors?: { id?: unknown; name?: unknown } | { id?: unknown; name?: unknown }[] | null;
}

/** Category names by id, for the move-to line. */
export type CategoryNames = ReadonlyMap<string, LocalizedText>;

/** Category ids that pending live edits ask to move an item to. */
export function proposedCategoryIds(rows: PendingEditRow[]): string[] {
  const ids = new Set<string>();
  for (const row of rows) {
    const proposed = row.proposed as { category_id?: unknown } | null;
    if (typeof proposed?.category_id === 'string') ids.add(proposed.category_id);
  }
  return [...ids];
}

export function parseEdit(row: PendingEditRow, categories: CategoryNames = new Map()): PendingEdit {
  const proposed = (typeof row.proposed === 'object' && row.proposed !== null ? row.proposed : {}) as Record<string, unknown>;
  const rawVariants = Array.isArray(proposed.variants) ? proposed.variants : [];
  const vendor = Array.isArray(row.vendors) ? row.vendors[0] : row.vendors;
  const live = Array.isArray(row.items) ? row.items[0] : row.items;
  const isChange = typeof row.item_id === 'string';
  return {
    id: row.id,
    kind: isChange ? 'change' : 'new',
    catalog: null,
    changes: isChange ? liveChanges(proposed, live) : [],
    renameTo: isChange && proposed.name !== undefined ? text(proposed.name) : null,
    moveToCategory:
      isChange && typeof proposed.category_id === 'string'
        ? (categories.get(proposed.category_id) ?? {})
        : null,
    archive: isChange && proposed.archive === true,
    preparation:
      isChange && typeof proposed.needs_preparation === 'boolean' ? proposed.needs_preparation : null,
    optionGroups: readOptions(proposed).groups,
    optionsProblem: readOptions(proposed).problem,
    vendorId: typeof vendor?.id === 'string' ? vendor.id : '',
    vendorName: text(vendor?.name),
    name: text(isChange ? live?.name : proposed.name),
    category: text(proposed.category),
    submittedAt: row.submitted_at,
    photoKey: typeof proposed.photo_ref === 'string' && proposed.photo_ref.startsWith('menus/') ? proposed.photo_ref : null,
    variants: rawVariants.map((raw) => {
      const variant = (typeof raw === 'object' && raw !== null ? raw : {}) as Record<string, unknown>;
      const label = text(variant.label);
      return {
        label: label.ar || label.en ? label : null,
        pricePiasters: typeof variant.price === 'number' ? variant.price : 0,
        available: variant.is_available !== false,
      };
    }),
  };
}

/**
 * The choices a proposal carries, in the vendor's order, or the reason they
 * cannot be read. A proposal with no option_groups key does not touch choices.
 */
function readOptions(proposed: Record<string, unknown>): {
  groups: PendingOptionGroup[] | null;
  problem: 'unreadable' | 'incomplete' | null;
} {
  if (!('option_groups' in proposed)) return { groups: null, problem: null };
  const raw = proposed.option_groups;
  if (!Array.isArray(raw)) return { groups: null, problem: 'unreadable' };
  const groups = parseOptionGroups(raw);
  const incomplete = groups.some(
    (group) => group.options.length === 0 || (!group.name.ar && !group.name.en),
  );
  return { groups, problem: incomplete ? 'incomplete' : null };
}

function parseOptionGroups(raw: unknown[]): PendingOptionGroup[] {
  return raw.map((entry): PendingOptionGroup => {
    const group = (typeof entry === 'object' && entry !== null ? entry : {}) as Record<string, unknown>;
    const options = Array.isArray(group.options) ? group.options : [];
    return {
      name: text(group.name),
      kind: group.kind === 'extra' ? 'extra' : 'choice',
      minSelect: typeof group.min_select === 'number' ? group.min_select : 0,
      maxSelect: typeof group.max_select === 'number' ? group.max_select : null,
      options: options.map((option): PendingOption => {
        const row = (typeof option === 'object' && option !== null ? option : {}) as Record<string, unknown>;
        return {
          name: text(row.name),
          pricePiasters: typeof row.price === 'number' ? row.price : 0,
          available: row.is_available !== false,
        };
      }),
    };
  });
}

function liveChanges(proposed: Record<string, unknown>, live: LiveItemRow | null | undefined): LiveChange[] {
  const sizes = new Map((live?.item_variants ?? []).map((variant) => [variant.id, variant]));
  const raw = Array.isArray(proposed.variants) ? proposed.variants : [];
  const changes = raw.map((entry): LiveChange => {
    const variant = (typeof entry === 'object' && entry !== null ? entry : {}) as Record<string, unknown>;
    const current = typeof variant.id === 'string' ? sizes.get(variant.id) : undefined;
    const label = text(current?.label);
    return {
      label: label.ar || label.en ? label : null,
      oldPricePiasters: typeof current?.price === 'number' ? current.price : null,
      newPricePiasters: typeof variant.price === 'number' ? variant.price : null,
      available: typeof variant.is_available === 'boolean' ? variant.is_available : null,
    };
  });
  if (typeof proposed.is_available === 'boolean') {
    changes.push({ label: null, oldPricePiasters: null, newPricePiasters: null, available: proposed.is_available });
  }
  return changes;
}

/** Postgres error codes the approve and reject functions raise, as one reason each. */
export function failureFor(error: { code?: string; message?: string }): ApprovalFailure {
  // a section removal refused at approval because items moved into it (0336):
  // the row stays pending and the admin has to send the vendor back to it
  if ((error.message ?? '').includes('section_removal:has_items')) return 'hasItems';
  switch (error.code) {
    case '42501':
      return 'notAllowed';
    case 'P0001':
    case 'P0002':
      return 'gone';
    case '22023':
    case '0A000':
      return 'invalid';
    default:
      return 'failed';
  }
}
