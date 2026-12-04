// Plain CSV for downloads. Every cell is quoted when it needs to be; a cell
// that starts with = + - or @ gets a leading apostrophe so a spreadsheet never
// runs it as a formula. The file starts with a byte order mark so Excel reads
// Arabic as UTF-8.

const FORMULA_START = /^[=+\-@\t\r]/;

export function csvCell(value: string | number): string {
  let text = String(value);
  if (typeof value === 'string' && FORMULA_START.test(text)) text = `'${text}`;
  return /[",\n\r]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}

export function toCsv(header: string[], rows: (string | number)[][]): string {
  return [header, ...rows].map((row) => row.map(csvCell).join(',')).join('\r\n') + '\r\n';
}

/** Whole piasters as a plain EGP amount with two decimals, no float maths: 12550 -> "125.50". */
export function piastersToEgp(piasters: number): string {
  const sign = piasters < 0 ? '-' : '';
  const abs = Math.abs(Math.round(piasters));
  return `${sign}${Math.floor(abs / 100)}.${String(abs % 100).padStart(2, '0')}`;
}

/** Browser download of a CSV text. Not for tests: it needs the DOM. */
export function downloadCsv(filename: string, csv: string): void {
  const url = URL.createObjectURL(new Blob(['\uFEFF', csv], { type: 'text/csv;charset=utf-8' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.append(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}
