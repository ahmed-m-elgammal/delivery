// The downloadable template: one example row so the vendor sees what each
// column holds. The header words are the ones the import recognises. The file
// starts with a byte order mark so Excel opens Arabic text correctly.

export const TEMPLATE_HEADER = ['name_ar', 'name_en', 'category', 'price', 'in_stock', 'photo'];

const EXAMPLE_ROW = ['شاورما فراخ', 'Chicken shawarma', 'Sandwiches', '45', 'yes', ''];

function quoteCell(value: string): string {
  return /[",\n\r]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

export function templateCsv(): string {
  const lines = [TEMPLATE_HEADER, EXAMPLE_ROW].map((row) => row.map(quoteCell).join(','));
  return `\uFEFF${lines.join('\r\n')}\r\n`;
}
