// The item library, as the vendor dashboard reads it: 41 shelves of products
// that belong to no shop, and a vendor adds one to his own menu at his own
// price.
//
// Two rules live here and nowhere else, so the screen cannot drift from them:
//
//  * a search does not fire on one or two letters. Ninety-four thousand
//    products answer a single letter with a page that has nothing to do with
//    what the shopkeeper meant, and every one of those keystrokes is a request
//    and a query. Three letters is where a prefix starts to mean something in
//    Arabic and in English.
//  * a page is 24 cards. The number is the phone's, and it is sent with the
//    request; the database clamps it as well (0329), so no build can ask for
//    the library in one answer.
//
// The folding of Arabic is the database's (menu_search_key, 0052) and is not
// repeated here: the screen sends what was typed and the server folds it, so
// جبنه and جبنة stay one word for good.

/** What one page of the library holds. A page that comes back full may have more behind it. */
export const LIBRARY_PAGE_SIZE = 24;

/** Below this many letters a search is not sent: the shopkeeper is still typing. */
export const LIBRARY_MIN_LETTERS = 3;

export interface LibrarySection {
  id: string;
  nameAr: string;
  nameEn: string;
}

export interface LibraryProduct {
  id: string;
  /** LIB-000001, the file's own code. This is all the add sends back. */
  code: string;
  nameAr: string;
  nameEn: string;
  /** library/<product>/<file>.webp, or '' for a product with no picture yet. */
  photoKey: string;
  sectionAr: string;
  sectionEn: string;
  /** The median of the shops that listed it, in piasters. A hint, never a price. */
  priceHint: number | null;
  /** The folded name the row was sorted by; the page cursor carries it back. */
  sortKey: string;
}

export interface LibraryCursor {
  sortKey: string;
  code: string;
}

interface NameJson {
  ar?: unknown;
  en?: unknown;
}

export interface LibraryRow {
  id: string;
  code: string;
  name: NameJson | null;
  photo_key: string | null;
  section_name: NameJson | null;
  price_hint: number | string | null;
  sort_key: string;
}

export interface LibrarySectionRow {
  id: string;
  name: NameJson | null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

export function parseSectionRow(row: LibrarySectionRow): LibrarySection {
  return {
    id: row.id,
    nameAr: text(row.name?.ar),
    nameEn: text(row.name?.en),
  };
}

export function parseLibraryRow(row: LibraryRow): LibraryProduct {
  return {
    id: row.id,
    code: text(row.code),
    nameAr: text(row.name?.ar),
    nameEn: text(row.name?.en),
    photoKey: text(row.photo_key),
    sectionAr: text(row.section_name?.ar),
    sectionEn: text(row.section_name?.en),
    priceHint: row.price_hint === null || row.price_hint === undefined ? null : Number(row.price_hint),
    sortKey: text(row.sort_key),
  };
}

/** The letters a query carries, spaces aside: what the three-letter rule counts. */
export function queryLetters(query: string): number {
  return [...query.replace(/\s+/g, '')].length;
}

/** True when a box has enough letters to be a search: three. An empty box is a browse, not a search. */
export function searchReady(query: string): boolean {
  return queryLetters(query) >= LIBRARY_MIN_LETTERS;
}

/** The cursor for the page after these rows, or null when there is nothing to carry. */
export function cursorAfter(products: LibraryProduct[]): LibraryCursor | null {
  const last = products[products.length - 1];
  return last ? { sortKey: last.sortKey, code: last.code } : null;
}

/**
 * Where a phone reads a library product's picture: /library/<product>/<file> on
 * the photo gateway, which serves the stored object library/<product>/<file>
 * (workers/menu-photos). Null when there is no key or no gateway in the build,
 * and the card draws its placeholder instead.
 */
export function libraryPhotoUrl(key: string, base: string): string | null {
  const stored = key.trim();
  const address = base.trim().replace(/\/+$/, '');
  if (stored === '' || address === '') return null;
  const path = stored.startsWith('library/') ? stored.slice('library/'.length) : stored;
  return `${address}/library/${path}`;
}

/** The name to read in this language, falling back to the other one rather than to nothing. */
export function libraryName(product: LibraryProduct, locale: 'ar' | 'en'): string {
  const first = locale === 'ar' ? product.nameAr : product.nameEn;
  const second = locale === 'ar' ? product.nameEn : product.nameAr;
  return first !== '' ? first : second;
}
