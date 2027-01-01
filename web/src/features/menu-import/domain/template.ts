// The downloadable template: example rows so the vendor sees what each
// column holds, including an item with two sizes. The header words are the ones the import recognises. The file
// starts with a byte order mark so Excel opens Arabic text correctly.
//
// There is no picture column: a sheet can only name a photo this shop already
// stores (menus/<shop>/<photo>.<ext>), which no spreadsheet has, so a picture
// column here would only teach vendors to fill in a file name the approve step
// refuses. Pictures are set on each item after approval (see photoRef.ts).

export const TEMPLATE_HEADER = ['name_ar', 'name_en', 'category', 'size', 'price', 'in_stock'];

// One plain item, then one item with two sizes: one row per size, same name and category.
const EXAMPLE_ROWS = [
  ['شاورما فراخ', 'Chicken shawarma', 'Sandwiches', '', '45', 'yes'],
  ['بيتزا مارجريتا', 'Margherita pizza', 'Pizza', 'وسط', '130', 'yes'],
  ['بيتزا مارجريتا', 'Margherita pizza', 'Pizza', 'كبير', '165', 'yes'],
];

function quoteCell(value: string): string {
  return /[",\n\r]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

export function templateCsv(): string {
  const lines = [TEMPLATE_HEADER, ...EXAMPLE_ROWS].map((row) => row.map(quoteCell).join(','));
  return `\uFEFF${lines.join('\r\n')}\r\n`;
}

/**
 * The template for the names mode: two columns, the English name the row is
 * matched on and the Arabic name it fills in. No price and no category, because
 * this sheet writes onto items that already have them.
 */
export const NAME_TEMPLATE_HEADER = ['name_en', 'name_ar'];

const NAME_EXAMPLE_ROWS = [
  ['Chicken shawarma', 'شاورما فراخ'],
  ['Panadol 500 mg', 'بنادول ٥٠٠ مجم'],
];

export function nameTemplateCsv(): string {
  const lines = [NAME_TEMPLATE_HEADER, ...NAME_EXAMPLE_ROWS].map((row) => row.map(quoteCell).join(','));
  return `\uFEFF${lines.join('\r\n')}\r\n`;
}
