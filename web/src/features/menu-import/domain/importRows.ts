// Turns parsed spreadsheet rows into menu items for the import preview. Nothing
// here writes anything: the screen shows the result and the vendor confirms.
// Errors are codes, never sentences, so the screen can show them in both
// languages from the dictionaries (AGENTS.md rule 2).
import { isStoredMenuPhotoKey } from './photoRef.ts';

export type ImportColumn =
  | 'name'
  | 'nameAr'
  | 'nameEn'
  | 'category'
  | 'size'
  | 'price'
  | 'inStock'
  | 'photo';

/** Header words vendors use, in English and Arabic, per column. Compared after normalizing. */
const HEADER_ALIASES: Record<ImportColumn, string[]> = {
  nameAr: ['name_ar', 'name ar', 'arabic name', 'الاسم بالعربي', 'الاسم عربي', 'الاسم بالعربية'],
  nameEn: ['name_en', 'name en', 'english name', 'الاسم بالانجليزي', 'الاسم انجليزي'],
  // one name column: Arabic or English is decided per row from the letters
  name: ['name', 'الاسم'],
  category: ['category', 'section', 'القسم', 'الفئة', 'التصنيف'],
  // optional: rows with the same name and category but different sizes become one item
  size: ['size', 'variant', 'الحجم', 'المقاس', 'الحجم المقاس'],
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
  | 'duplicate'
  | 'sizeMissing'
  /**
   * The picture cell is not a photo this shop already stores, so approval would
   * refuse the row (0373). Caught here, once, instead of 3,918 times at approve.
   */
  | 'photoNotStored';

export interface ImportItem {
  /** Spreadsheet row number, header being row 1, so the vendor can find it. */
  line: number;
  nameAr: string;
  nameEn: string;
  category: string;
  /** Size label as typed ("وسط", "L", "250 g"), empty for a plain item. */
  size: string;
  pricePiasters: number;
  available: boolean;
  /**
   * A photo key this shop already stores (menus/<shop>/<photo>.<ext>), or null.
   * A file name from the sheet is never kept: the approve step can only accept a
   * stored key, so a sheet that names a file is refused row by row instead of
   * being queued to fail (see photoRef.ts).
   */
  photoRef: string | null;
}

export interface ImportVariant {
  line: number;
  size: string;
  pricePiasters: number;
  available: boolean;
}

/** One menu item with one variant per size row (schema-v1 item_variants). */
export interface ImportProduct {
  nameAr: string;
  nameEn: string;
  category: string;
  photoRef: string | null;
  variants: ImportVariant[];
  /** True when the shop sells this by the kilo rather than by the piece (0373). */
  soldByWeight?: boolean;
  /** Integer piasters for one kilo; only a weighed item has one. */
  pricePerKgPiasters?: number;
  /** The amounts the shop sells it in, in grams, in the shop's order. */
  weightGrams?: number[];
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
  /** Valid rows (one per size for a sized item). */
  validCount: number;
  errorCount: number;
  /** Items the valid rows make up: rows sharing name and category are one item. */
  products: ImportProduct[];
  /**
   * Rows refused because the picture column named a file rather than a stored
   * photo. The screen says so once, above the list, instead of leaving the
   * vendor to read a thousand identical chips.
   */
  photoProblemCount: number;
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

const CURRENCY = '(?:egp|l\\.?e\\.?|جنيه|ج\\.م\\.?|ج|£)';
const CURRENCY_END = new RegExp(`${CURRENCY}$`);
const CURRENCY_START = new RegExp(`^${CURRENCY}`);

/** Pounds as typed ("45", "45.5", "٤٥٫٥", "1,250.00") to integer piasters, or null. */
export function parsePricePiasters(raw: string): number | null {
  let text = normalizeText(raw).replace(/[٫]/g, '.').replace(/[٬\s]/g, '');
  // currency as printed on real menus: "100 جنيه", "LE 220", "ج.م 100", "45 L.E.", "£100", "100/-", "100-"
  text = text.replace(CURRENCY_END, '').replace(CURRENCY_START, '').replace(/\/?-$/, '');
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

export function mapHeader(header: string[]): Partial<Record<ImportColumn, number>> {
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

/** The item a row belongs to: sizes of one product share it. */
function productKey(item: ImportItem): string {
  return `${normalizeText(item.category)}|${normalizeText(item.nameAr)}|${normalizeText(item.nameEn)}`;
}

function itemKey(item: ImportItem): string {
  return `${productKey(item)}|${normalizeText(item.size)}`;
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
    return { headerOk: false, rows: [], validCount: 0, errorCount: 0, products: [], photoProblemCount: 0 };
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
    // the picture column can only name a photo this shop already stores. A file
    // name is refused here: approve_item_edit refuses it too (0373), and the
    // vendor has to hear that before the sheet is sent, not after 3,918 refusals.
    if (photo !== '' && !isStoredMenuPhotoKey(photo)) errors.push('photoNotStored');
    const item: ImportItem = {
      line,
      nameAr,
      nameEn,
      category,
      size: cell(row, 'size').trim(),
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

  flagMissingSizes(rows);
  const errorCount = rows.filter((row) => row.errors.length > 0).length;
  return {
    headerOk: true,
    rows,
    validCount: rows.length - errorCount,
    errorCount,
    products: groupProducts(rows),
    photoProblemCount: rows.filter((row) => row.errors.includes('photoNotStored')).length,
  };
}

/**
 * An item with sizes needs a size on every row: a row with no size beside
 * sized rows of the same item is flagged, never silently turned into a size.
 */
function flagMissingSizes(rows: ImportRowResult[]): void {
  const sized = new Set<string>();
  for (const row of rows) if (row.item && row.item.size !== '') sized.add(productKey(row.item));
  for (const row of rows) {
    if (row.item && row.item.size === '' && sized.has(productKey(row.item))) {
      row.errors.push('sizeMissing');
      row.item = null;
    }
  }
}

/** Valid rows to items, in sheet order; rows with a size become variants of one item. */
function groupProducts(rows: ImportRowResult[]): ImportProduct[] {
  const products = new Map<string, ImportProduct>();
  for (const { item } of rows) {
    if (!item) continue;
    const key = productKey(item);
    const product = products.get(key) ?? {
      nameAr: item.nameAr,
      nameEn: item.nameEn,
      category: item.category,
      photoRef: item.photoRef,
      variants: [],
    };
    product.photoRef ??= item.photoRef;
    product.variants.push({
      line: item.line,
      size: item.size,
      pricePiasters: item.pricePiasters,
      available: item.available,
    });
    products.set(key, product);
  }
  return [...products.values()];
}
