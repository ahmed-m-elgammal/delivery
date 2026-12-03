// Turns parsed spreadsheet rows into menu items for the import preview. Nothing
// here writes anything: the screen shows the result and the vendor confirms.
// Errors are codes, never sentences, so the screen can show them in both
// languages from the dictionaries (AGENTS.md rule 2).

export type ImportColumn = 'name' | 'nameAr' | 'nameEn' | 'category' | 'price' | 'inStock' | 'photo';

/** Header words vendors use, in English and Arabic, per column. Compared after normalizing. */
const HEADER_ALIASES: Record<ImportColumn, string[]> = {
  nameAr: ['name_ar', 'name ar', 'arabic name', 'الاسم بالعربي', 'الاسم عربي', 'الاسم بالعربية'],
  nameEn: ['name_en', 'name en', 'english name', 'الاسم بالانجليزي', 'الاسم انجليزي'],
  // one name column: Arabic or English is decided per row from the letters
  name: ['name', 'الاسم'],
  category: ['category', 'section', 'القسم', 'الفئة', 'التصنيف'],
  price: ['price', 'price egp', 'السعر'],
  inStock: ['in_stock', 'in stock', 'available', 'متاح', 'متوفر'],
  photo: ['photo', 'image', 'الصورة', 'صورة'],
};

export type ImportErrorCode =
  | 'nameMissing'
  | 'categoryMissing'
  | 'priceMissing'
  | 'priceInvalid'
  | 'inStockInvalid'
  | 'duplicate';

export interface ImportItem {
  /** Spreadsheet row number, header being row 1, so the vendor can find it. */
  line: number;
  nameAr: string;
  nameEn: string;
  category: string;
  pricePiasters: number;
  available: boolean;
  /**
   * File name of a photo to match later. Kept as typed; matching photos to items
   * is a later slice, this is the place it plugs in.
   */
  photoRef: string | null;
}

export interface ImportRowResult {
  line: number;
  /** The row's cells as typed, so a broken row can be shown back to the vendor. */
  cells: string[];
  item: ImportItem | null;
  errors: ImportErrorCode[];
}

export interface ImportPreview {
  /** False when the header lacks a name or price column; rows is then empty. */
  headerOk: boolean;
  rows: ImportRowResult[];
  validCount: number;
  errorCount: number;
}

const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';
const EASTERN_INDIC = '۰۱۲۳۴۵۶۷۸۹';

/** Western digits, one letter form for alef and ya, no diacritics, lower case. */
export function normalizeText(value: string): string {
  return value
    .replace(/[٠-٩]/g, (d) => String(ARABIC_INDIC.indexOf(d)))
    .replace(/[۰-۹]/g, (d) => String(EASTERN_INDIC.indexOf(d)))
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[_\s]+/g, ' ')
    .trim()
    .toLowerCase();
}

/** Pounds as typed ("45", "45.5", "٤٥٫٥", "1,250.00") to integer piasters, or null. */
export function parsePricePiasters(raw: string): number | null {
  let text = normalizeText(raw).replace(/[٫]/g, '.').replace(/[٬\s]/g, '');
  text = text.replace(/(egp|le|جنيه|ج\.م|ج)$/, '');
  if (text === '') return null;
  // "1,250.50" thousands commas; "45,5" a decimal comma
  if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(text)) text = text.replace(/,/g, '');
  else if (/^\d+,\d{1,2}$/.test(text)) text = text.replace(',', '.');
  if (!/^\d+(\.\d{1,2})?$/.test(text)) return null;
  const [pounds = '0', fraction = ''] = text.split('.');
  return Number(pounds) * 100 + Number(fraction.padEnd(2, '0'));
}

const YES = ['yes', 'y', 'true', '1', 'نعم', 'متاح', 'متوفر'];
const NO = ['no', 'n', 'false', '0', 'لا', 'غير متاح', 'غير متوفر', 'خلصان', 'out'];

/** Blank means in stock: a vendor listing a product expects it orderable. */
function parseInStock(raw: string): boolean | null {
  const word = normalizeText(raw);
  if (word === '' || YES.includes(word)) return true;
  if (NO.includes(word)) return false;
  return null;
}

function mapHeader(header: string[]): Partial<Record<ImportColumn, number>> {
  const columns: Partial<Record<ImportColumn, number>> = {};
  header.forEach((cell, index) => {
    const word = normalizeText(cell);
    for (const column of Object.keys(HEADER_ALIASES) as ImportColumn[]) {
      const aliases = HEADER_ALIASES[column].map(normalizeText);
      if (columns[column] === undefined && aliases.includes(word)) columns[column] = index;
    }
  });
  return columns;
}

function itemKey(item: ImportItem): string {
  return `${normalizeText(item.category)}|${normalizeText(item.nameAr)}|${normalizeText(item.nameEn)}`;
}

const ARABIC_LETTER = /[\u0600-\u06FF]/;

const isBlank = (row: string[]): boolean => row.every((value) => value === '');

/**
 * Validates every row of a parsed sheet. The first row with content is the
 * header. Blank rows (vendors leave them between categories) are skipped, and
 * each result's line is its row number in the sheet.
 *
 * The header must have a name, a category and a price column. Category is
 * required because every menu item sits in one; a sheet without that column
 * would otherwise show every row as broken.
 */
export function previewImport(sheet: string[][]): ImportPreview {
  const headerIndex = sheet.findIndex((row) => !isBlank(row));
  const header = sheet[headerIndex] ?? [];
  const columns = mapHeader(header);
  const hasName =
    columns.nameAr !== undefined || columns.nameEn !== undefined || columns.name !== undefined;
  if (headerIndex < 0 || !hasName || columns.category === undefined || columns.price === undefined) {
    return { headerOk: false, rows: [], validCount: 0, errorCount: 0 };
  }
  const body = sheet.slice(headerIndex + 1).map((row, offset) => ({ row, line: headerIndex + offset + 2 }));
  const cell = (row: string[], column: ImportColumn): string => {
    const index = columns[column];
    return index === undefined ? '' : (row[index] ?? '');
  };

  const seen = new Set<string>();
  const rows = body.filter(({ row }) => !isBlank(row)).map(({ row, line }): ImportRowResult => {
    const errors: ImportErrorCode[] = [];
    const plainName = cell(row, 'name');
    const plainIsArabic = ARABIC_LETTER.test(plainName);
    const nameAr = cell(row, 'nameAr') || (plainIsArabic ? plainName : '');
    const nameEn = cell(row, 'nameEn') || (plainIsArabic ? '' : plainName);
    const category = cell(row, 'category');
    if (nameAr === '' && nameEn === '') errors.push('nameMissing');
    if (category === '') errors.push('categoryMissing');

    const priceText = cell(row, 'price');
    const price = parsePricePiasters(priceText);
    if (priceText === '') errors.push('priceMissing');
    else if (price === null || price <= 0) errors.push('priceInvalid');

    const available = parseInStock(cell(row, 'inStock'));
    if (available === null) errors.push('inStockInvalid');

    const photo = cell(row, 'photo');
    const item: ImportItem = {
      line,
      nameAr,
      nameEn,
      category,
      pricePiasters: price ?? 0,
      available: available ?? true,
      photoRef: photo === '' ? null : photo,
    };
    if (errors.length === 0) {
      const key = itemKey(item);
      if (seen.has(key)) errors.push('duplicate');
      seen.add(key);
    }
    return { line, cells: row, item: errors.length === 0 ? item : null, errors };
  });

  const errorCount = rows.filter((row) => row.errors.length > 0).length;
  return { headerOk: true, rows, validCount: rows.length - errorCount, errorCount };
}
