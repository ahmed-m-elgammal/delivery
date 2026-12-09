// The item sheet: the things a drag cannot say. A name in both languages, the
// preparation switch, and a price per size, gathered into ONE proposal.
//
// One proposal, not three, because the database keeps one pending row per item
// (`item_edits_one_pending_per_item`): a second insert for the same item is
// refused with 23505, and the vendor cannot withdraw the first. `proposed`
// accepts name, needs_preparation and variants together, and the admin's queue
// reads each key on its own, so a vendor who renames and reprices in one visit
// sends one row that says both.
import { checkPrice, priceInputText, type ItemEdit, type MenuItem } from '../../menu/domain/menu.ts';

/** What the sheet shows and what the vendor typed. */
export interface SheetDraft {
  nameAr: string;
  nameEn: string;
  needsPreparation: boolean;
  /** Price text per size id, exactly as typed. */
  prices: Record<string, string>;
}

export type SheetProblem = 'noChange' | 'blankName' | 'badPrice';

export interface SheetResult {
  /** The one pending row to insert, or null when there is nothing to send. */
  edit: ItemEdit | null;
  problem: SheetProblem | null;
}

export function draftFor(item: MenuItem): SheetDraft {
  return {
    nameAr: item.nameAr,
    nameEn: item.nameEn,
    needsPreparation: item.needsPreparation,
    prices: Object.fromEntries(
      item.variants.map((variant) => [variant.id, priceInputText(variant.pricePiasters)]),
    ),
  };
}

/**
 * The proposal for one item, or the reason there is none. Only what the vendor
 * actually moved is included: the server applies every key it is handed, so an
 * untouched name must not be sent back at all.
 */
export function sheetEdit(
  item: MenuItem,
  draft: SheetDraft,
  parsePrice: (text: string) => number | null,
): SheetResult {
  const nameMoved = draft.nameAr.trim() !== item.nameAr.trim() || draft.nameEn.trim() !== item.nameEn.trim();
  if (nameMoved && draft.nameAr.trim() === '' && draft.nameEn.trim() === '') {
    return { edit: null, problem: 'blankName' };
  }
  const variants: Array<{ id: string; price: number }> = [];
  for (const variant of item.variants) {
    const text = draft.prices[variant.id];
    if (text === undefined) continue;
    const checked = checkPrice(text, parsePrice);
    if (!checked.ok) return { edit: null, problem: 'badPrice' };
    if (checked.piasters !== variant.pricePiasters) variants.push({ id: variant.id, price: checked.piasters });
  }
  const preparationMoved = draft.needsPreparation !== item.needsPreparation;
  if (!nameMoved && !preparationMoved && variants.length === 0) {
    return { edit: null, problem: 'noChange' };
  }
  return {
    edit: {
      kind: 'details',
      itemId: item.id,
      name: nameMoved ? { ar: draft.nameAr, en: draft.nameEn } : null,
      needsPreparation: preparationMoved ? draft.needsPreparation : null,
      variants,
    },
    problem: null,
  };
}
