// Adding one item from the grid.
//
// A vendor cannot write a live item (items is select-only for them, 0022), so an
// added item takes the same door an imported one takes: a pending item_edits row
// an admin approves (0031, 0032). The shape is the one the import already
// builds, so the approval screen, the duplicate guard and the customer menu see
// nothing new - only the way the vendor typed it is different.
import type { ImportProduct } from '../../menu-import/domain/importRows.ts';
import { buildProposal, type ProposedItem } from '../../menu-import/domain/proposals.ts';

/** What the add-item form holds. The price is the text the vendor typed, in pounds. */
export interface NewItemForm {
  nameAr: string;
  nameEn: string;
  price: string;
  /** A supermarket sells some things by the kilo (rules-v1 section 10). A form
   *  that predates the switch leaves it undefined, which is a plain item. */
  soldByWeight?: boolean;
  /** The kilo price, in pounds, as typed. Only a weighed item has one. */
  pricePerKilo?: string;
  /** The amounts it is sold in, in grams, as typed: "250, 500, 1000". */
  amountsGrams?: string;
}

export type NewItemProblem =
  | 'nameMissing'
  | 'priceBad'
  | 'kiloPriceBad'
  | 'amountsMissing'
  | 'amountsBad';

export type NewItemCheck = { ok: true; product: ImportProduct } | { ok: false; problem: NewItemProblem };

export const emptyNewItem: NewItemForm = {
  nameAr: '',
  nameEn: '',
  price: '',
  soldByWeight: false,
  pricePerKilo: '',
  amountsGrams: '',
};

/** The amounts a vendor typed, in grams, in the order they typed them. */
export function typedAmounts(raw: string): number[] | null {
  const parts = raw
    .split(/[,،]/)
    .map((part) => part.trim())
    .filter((part) => part !== '');
  const grams: number[] = [];
  for (const part of parts) {
    if (!/^\d+$/.test(part)) return null;
    const value = Number(part);
    if (!Number.isFinite(value) || value <= 0 || value > 100000) return null;
    grams.push(value);
  }
  return grams;
}

/** The catalog a typed section names, in the language the database can match. */
export function sectionName(nameAr: string, nameEn: string): string {
  return nameAr.trim() !== '' ? nameAr.trim() : nameEn.trim();
}

/**
 * Checks the form the way the import checks a row: a name in at least one
 * language and a price above zero. `section` is the column's own name, so the
 * approval creates the item in the catalog the vendor clicked.
 */
export function checkNewItem(
  form: NewItemForm,
  section: string,
  parse: (raw: string) => number | null,
): NewItemCheck {
  if (form.nameAr.trim() === '' && form.nameEn.trim() === '') return { ok: false, problem: 'nameMissing' };
  if (form.soldByWeight === true) {
    // a weighed item is priced by the kilo, not by the piece: the piece price is
    // not asked for, and the two things 0373 refuses are refused here first
    const perKilo = parse(form.pricePerKilo ?? '');
    // zero is not a price: the plain path below refuses it the same way, and
    // 0373 refuses it at approval with words meant for a developer
    if (perKilo === null || perKilo <= 0) return { ok: false, problem: 'kiloPriceBad' };
    const grams = typedAmounts(form.amountsGrams ?? '');
    if (grams === null) return { ok: false, problem: 'amountsBad' };
    if (grams.length === 0) return { ok: false, problem: 'amountsMissing' };
    return {
      ok: true,
      product: {
        nameAr: form.nameAr.trim(),
        nameEn: form.nameEn.trim(),
        category: section,
        photoRef: null,
        // the variant row a line points at, priced zero: the kilo price is the
        // money, and 0373 writes both
        variants: [{ line: 1, size: '', pricePiasters: 0, available: true }],
        soldByWeight: true,
        pricePerKgPiasters: perKilo,
        weightGrams: grams,
      },
    };
  }
  const piasters = parse(form.price);
  if (piasters === null || piasters <= 0) return { ok: false, problem: 'priceBad' };
  return {
    ok: true,
    product: {
      nameAr: form.nameAr.trim(),
      nameEn: form.nameEn.trim(),
      category: section,
      photoRef: null,
      variants: [{ line: 1, size: '', pricePiasters: piasters, available: true }],
    },
  };
}

/** The proposal the approval queue will hold for this item. */
export function newItemProposal(product: ImportProduct): ProposedItem {
  return buildProposal(product);
}
