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
import { typedAmounts } from './newItem.ts';

/** What the sheet shows and what the vendor typed. */
export interface SheetDraft {
  nameAr: string;
  nameEn: string;
  needsPreparation: boolean;
  /** Price text per size id, exactly as typed. */
  prices: Record<string, string>;
  /** True when the shop sells this by the kilo (rules-v1 section 10). */
  soldByWeight: boolean;
  /** The kilo price in pounds, as typed. Only a weighed item has one. */
  pricePerKilo: string;
  /** The amounts it is sold in, in grams, as typed: "250, 500, 1000". */
  amountsGrams: string;
}

export type SheetProblem =
  | 'noChange'
  | 'blankName'
  | 'badPrice'
  | 'kiloPriceBad'
  | 'amountsMissing'
  | 'amountsBad';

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
    // what the item is today, so a weighed item opens on its own kilo price and
    // amounts rather than an empty form that would wipe them on save
    soldByWeight: item.soldByWeight === true,
    pricePerKilo:
      item.pricePerKgPiasters === null || item.pricePerKgPiasters === undefined
        ? ''
        : priceInputText(item.pricePerKgPiasters),
    amountsGrams: (item.weightGrams ?? []).join(', '),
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
  // a weighed item's sizes are not what a customer pays for: the kilo price is,
  // and the variant row is only what a line points at. So the size prices are
  // not checked while the item is weighed - they are read again the moment it
  // is switched back to a plain item.
  for (const variant of draft.soldByWeight ? [] : item.variants) {
    const text = draft.prices[variant.id];
    if (text === undefined) continue;
    const checked = checkPrice(text, parsePrice);
    if (!checked.ok) return { edit: null, problem: 'badPrice' };
    if (checked.piasters !== variant.pricePiasters) variants.push({ id: variant.id, price: checked.piasters });
  }
  const preparationMoved = draft.needsPreparation !== item.needsPreparation;

  // the weight, when the vendor moved it. A weighed item must have a kilo price
  // and at least one amount, which is what the server refuses at approval, so it
  // is refused here first.
  let weightMoved = draft.soldByWeight !== (item.soldByWeight === true);
  let pricePerKg: number | null = null;
  let weightGrams: number[] | null = null;
  if (draft.soldByWeight) {
    const perKilo = checkPrice(draft.pricePerKilo, parsePrice);
    if (!perKilo.ok) return { edit: null, problem: 'kiloPriceBad' };
    const grams = typedAmounts(draft.amountsGrams);
    if (grams === null) return { edit: null, problem: 'amountsBad' };
    if (grams.length === 0) return { edit: null, problem: 'amountsMissing' };
    if (perKilo.piasters !== (item.pricePerKgPiasters ?? null)) {
      pricePerKg = perKilo.piasters;
      weightMoved = true;
    }
    if (grams.join(',') !== (item.weightGrams ?? []).join(',')) {
      weightGrams = grams;
      weightMoved = true;
    }
  }

  if (!nameMoved && !preparationMoved && variants.length === 0 && !weightMoved) {
    return { edit: null, problem: 'noChange' };
  }
  return {
    edit: {
      kind: 'details',
      itemId: item.id,
      name: nameMoved ? { ar: draft.nameAr, en: draft.nameEn } : null,
      needsPreparation: preparationMoved ? draft.needsPreparation : null,
      variants,
      // false clears all three on the server (0376); true sends what moved
      soldByWeight: weightMoved ? draft.soldByWeight : null,
      pricePerKg,
      weightGrams,
    },
    problem: null,
  };
}
