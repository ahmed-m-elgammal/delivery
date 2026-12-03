// Reads pasted spreadsheet text or an uploaded CSV into rows of cells. Excel
// copies cells as tab-separated text and saves CSV with commas or, in Arabic
// regions, semicolons, so the separator is detected from the first line.

const SEPARATORS = ['\t', ',', ';'] as const;

function detectSeparator(text: string): string {
  // the first line with content, the same row the header check uses
  const firstLine = text.split(/\r?\n/).find((line) => line.trim() !== '') ?? '';
  let best: string = ',';
  let bestCount = 0;
  for (const separator of SEPARATORS) {
    const count = firstLine.split(separator).length - 1;
    if (count > bestCount) {
      best = separator;
      bestCount = count;
    }
  }
  return best;
}

/**
 * Splits text into rows of trimmed cells. Quoted cells may hold separators,
 * quotes ("") and line breaks. Blank rows are kept (as rows of empty cells) so a
 * row's position is its spreadsheet row number; only blank rows at the very end
 * are dropped.
 */
export function parseDelimited(input: string): string[][] {
  const text = input.replace(/^\uFEFF/, '');
  const separator = detectSeparator(text);
  const rows: string[][] = [];
  let row: string[] = [];
  let cell = '';
  let quoted = false;

  const endCell = () => {
    row.push(cell.trim());
    cell = '';
  };
  const endRow = () => {
    endCell();
    rows.push(row);
    row = [];
  };

  for (let i = 0; i < text.length; i += 1) {
    const char = text[i] as string;
    if (quoted) {
      if (char === '"' && text[i + 1] === '"') {
        cell += '"';
        i += 1;
      } else if (char === '"') {
        quoted = false;
      } else if (char !== '\r') {
        // a stray carriage return from a Windows line break inside a cell
        cell += char;
      }
    } else if (char === '"' && cell === '') {
      quoted = true;
    } else if (char === separator) {
      endCell();
    } else if (char === '\n') {
      endRow();
    } else if (char !== '\r') {
      cell += char;
    }
  }
  endRow();
  while (rows.length > 0 && rows[rows.length - 1]?.every((value) => value === '')) rows.pop();
  return rows;
}
