// The branch menu: categories and the items a vendor turns on and off during a
// shift. These are rows in the menu tables; the fixture below is what the review
// build reads until the menu API is wired.
//
// The list will be read a page at a time from the server (Ali 52847765: small
// queries, keyset pagination). The fixture below slices an in-memory array by
// page number, which is offset paging, so it only looks like the paged read the
// screen needs: same page size, total count and next-page control. The real
// repository call will be keyset, and this slice goes away with the fixture.

export interface MenuCategory {
  id: string;
  nameAr: string;
  nameEn: string;
}

export interface MenuItem {
  id: string;
  categoryId: string;
  nameAr: string;
  nameEn: string;
  pricePiasters: number;
  /** False when the vendor ran out: the item stays on the menu, marked out. */
  available: boolean;
}

export const MENU_CATEGORIES: MenuCategory[] = [
  { id: 'sandwiches', nameAr: 'سندوتشات', nameEn: 'Sandwiches' },
  { id: 'grills', nameAr: 'مشاوي', nameEn: 'Grills' },
  { id: 'sides', nameAr: 'أطباق جانبية', nameEn: 'Sides' },
  { id: 'drinks', nameAr: 'مشروبات', nameEn: 'Drinks' },
  { id: 'desserts', nameAr: 'حلو', nameEn: 'Desserts' },
];

export const MENU_ITEMS: MenuItem[] = [
  { id: 'sh-1', categoryId: 'sandwiches', nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', pricePiasters: 4500, available: true },
  { id: 'sh-2', categoryId: 'sandwiches', nameAr: 'شاورما لحمة', nameEn: 'Beef shawarma', pricePiasters: 5500, available: true },
  { id: 'sh-3', categoryId: 'sandwiches', nameAr: 'فاهيتا فراخ', nameEn: 'Chicken fajita', pricePiasters: 6000, available: false },
  { id: 'sh-4', categoryId: 'sandwiches', nameAr: 'سندوتش كفتة', nameEn: 'Kofta sandwich', pricePiasters: 5000, available: true },
  { id: 'gr-1', categoryId: 'grills', nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', pricePiasters: 12000, available: true },
  { id: 'gr-2', categoryId: 'grills', nameAr: 'مشكل مشاوي', nameEn: 'Mixed grill', pricePiasters: 18000, available: true },
  { id: 'gr-3', categoryId: 'grills', nameAr: 'كباب', nameEn: 'Kebab', pricePiasters: 14000, available: true },
  { id: 'gr-4', categoryId: 'grills', nameAr: 'حمام محشي', nameEn: 'Stuffed pigeon', pricePiasters: 21000, available: false },
  { id: 'sd-1', categoryId: 'sides', nameAr: 'أرز', nameEn: 'Rice', pricePiasters: 3000, available: true },
  { id: 'sd-2', categoryId: 'sides', nameAr: 'سلطة', nameEn: 'Salad', pricePiasters: 2500, available: true },
  { id: 'sd-3', categoryId: 'sides', nameAr: 'بطاطس', nameEn: 'Fries', pricePiasters: 3500, available: true },
  { id: 'dr-1', categoryId: 'drinks', nameAr: 'بيبسي', nameEn: 'Pepsi', pricePiasters: 1500, available: true },
  { id: 'dr-2', categoryId: 'drinks', nameAr: 'عصير مانجا', nameEn: 'Mango juice', pricePiasters: 2500, available: false },
  { id: 'ds-1', categoryId: 'desserts', nameAr: 'أم علي', nameEn: 'Om Ali', pricePiasters: 4000, available: true },
];

/** Items per page. The server sends one page at a time, never the whole menu. */
export const MENU_PAGE_SIZE = 8;

export interface MenuPage {
  items: MenuItem[];
  /** Total items matching the filter, for the "8 of 14" line. */
  total: number;
  page: number;
  pageCount: number;
}

/**
 * The page of items for a category filter and a search word.
 *
 * Search compares exact letter forms, so an item typed with a bare alef will not
 * match one stored with a hamza (ا vs أ). Real menu data needs the word
 * normalized on both sides before that comparison.
 */
export function menuPage(
  items: MenuItem[],
  categoryId: string | null,
  query: string,
  page: number,
): MenuPage {
  const word = query.trim().toLowerCase();
  const filtered = items.filter((item) => {
    const inCategory = categoryId === null || item.categoryId === categoryId;
    const matches =
      word === '' || item.nameAr.includes(word) || item.nameEn.toLowerCase().includes(word);
    return inCategory && matches;
  });
  const pageCount = Math.max(1, Math.ceil(filtered.length / MENU_PAGE_SIZE));
  const safePage = Math.min(Math.max(page, 1), pageCount);
  const start = (safePage - 1) * MENU_PAGE_SIZE;
  return {
    items: filtered.slice(start, start + MENU_PAGE_SIZE),
    total: filtered.length,
    page: safePage,
    pageCount,
  };
}
