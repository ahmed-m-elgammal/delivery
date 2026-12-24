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
}

export type NewItemProblem = 'nameMissing' | 'priceBad';

export type NewItemCheck = { ok: true; product: ImportProduct } | { ok: false; problem: NewItemProblem };

export const emptyNewItem: NewItemForm = { nameAr: '', nameEn: '', price: '' };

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
