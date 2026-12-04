// The downloadable template: example rows so the vendor sees what each
// column holds, including an item with two sizes. The header words are the ones the import recognises. The file
// starts with a byte order mark so Excel opens Arabic text correctly.

export const TEMPLATE_HEADER = ['name_ar', 'name_en', 'category', 'size', 'price', 'in_stock', 'photo'];

// One plain item, then one item with two sizes: one row per size, same name and category.
const EXAMPLE_ROWS = [
  ['شاورما فراخ', 'Chicken shawarma', 'Sandwiches', '', '45', 'yes', ''],
  ['بيتزا مارجريتا', 'Margherita pizza', 'Pizza', 'وسط', '130', 'yes', ''],
  ['بيتزا مارجريتا', 'Margherita pizza', 'Pizza', 'كبير', '165', 'yes', ''],
];

function quoteCell(value: string): string {
  return /[",\n\r]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

export function templateCsv(): string {
  const lines = [TEMPLATE_HEADER, ...EXAMPLE_ROWS].map((row) => row.map(quoteCell).join(','));
  return `\uFEFF${lines.join('\r\n')}\r\n`;
}
