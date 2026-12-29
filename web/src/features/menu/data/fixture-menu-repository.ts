// Demo build only (no Supabase config): an in-memory menu with the same
// repository shape, so the screens render and every state can be looked at.
// A configured build never reads this file (see ./index.ts).
import {
  MENU_PAGE_SIZE,
  type MenuCategory,
  type MenuItem,
  type ItemEdit,
} from '../domain/menu';
import type { ItemOptionGroup } from '../domain/itemOptions';
import { MenuError, type MenuRepository } from './menu-repository';

const CATEGORIES: MenuCategory[] = [
  { id: 'sandwiches', nameAr: 'سندوتشات', nameEn: 'Sandwiches' },
  { id: 'grills', nameAr: 'مشاوي', nameEn: 'Grills' },
  { id: 'sides', nameAr: 'أطباق جانبية', nameEn: 'Sides' },
  { id: 'drinks', nameAr: 'مشروبات', nameEn: 'Drinks' },
  { id: 'desserts', nameAr: 'حلو', nameEn: 'Desserts' },
];


// needsPreparation and the picture keys are added below, so the demo rows do
// not repeat them
const ITEMS: Array<
  Omit<
    MenuItem,
    'needsPreparation' | 'imageKey' | 'pendingPhotoKey' | 'pendingPhotoRemoved' | 'soldByWeight' | 'pricePerKgPiasters' | 'weightGrams'
  >
> = [
  { id: 'sh-1', categoryId: 'sandwiches', nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', available: true, pendingEdit: false, sortOrder: 1, variants: [{ id: 'sh-1-v', labelAr: '', labelEn: '', pricePiasters: 4500 }] },
  { id: 'sh-2', categoryId: 'sandwiches', nameAr: 'شاورما لحمة', nameEn: 'Beef shawarma', available: true, pendingEdit: false, sortOrder: 2, variants: [{ id: 'sh-2-s', labelAr: 'وسط', labelEn: 'Medium', pricePiasters: 5500 }, { id: 'sh-2-l', labelAr: 'كبير', labelEn: 'Large', pricePiasters: 7500 }] },
  { id: 'sh-3', categoryId: 'sandwiches', nameAr: 'فاهيتا فراخ', nameEn: 'Chicken fajita', available: false, pendingEdit: false, sortOrder: 3, variants: [{ id: 'sh-3-v', labelAr: '', labelEn: '', pricePiasters: 6000 }] },
  { id: 'sh-4', categoryId: 'sandwiches', nameAr: 'سندوتش كفتة', nameEn: 'Kofta sandwich', available: true, pendingEdit: false, sortOrder: 4, variants: [{ id: 'sh-4-v', labelAr: '', labelEn: '', pricePiasters: 5000 }] },
  { id: 'gr-1', categoryId: 'grills', nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', available: true, pendingEdit: false, sortOrder: 5, variants: [{ id: 'gr-1-v', labelAr: '', labelEn: '', pricePiasters: 12000 }] },
  { id: 'gr-2', categoryId: 'grills', nameAr: 'مشكل مشاوي', nameEn: 'Mixed grill', available: true, pendingEdit: false, sortOrder: 6, variants: [{ id: 'gr-2-v', labelAr: '', labelEn: '', pricePiasters: 18000 }] },
  { id: 'gr-3', categoryId: 'grills', nameAr: 'كباب', nameEn: 'Kebab', available: true, pendingEdit: true, sortOrder: 7, variants: [{ id: 'gr-3-v', labelAr: '', labelEn: '', pricePiasters: 14000 }] },
  { id: 'gr-4', categoryId: 'grills', nameAr: 'حمام محشي', nameEn: 'Stuffed pigeon', available: false, pendingEdit: false, sortOrder: 8, variants: [{ id: 'gr-4-v', labelAr: '', labelEn: '', pricePiasters: 21000 }] },
  { id: 'sd-1', categoryId: 'sides', nameAr: 'أرز', nameEn: 'Rice', available: true, pendingEdit: false, sortOrder: 9, variants: [{ id: 'sd-1-v', labelAr: '', labelEn: '', pricePiasters: 3000 }] },
  { id: 'sd-2', categoryId: 'sides', nameAr: 'سلطة', nameEn: 'Salad', available: true, pendingEdit: false, sortOrder: 10, variants: [{ id: 'sd-2-v', labelAr: '', labelEn: '', pricePiasters: 2500 }] },
  { id: 'sd-3', categoryId: 'sides', nameAr: 'بطاطس', nameEn: 'Fries', available: true, pendingEdit: false, sortOrder: 11, variants: [{ id: 'sd-3-v', labelAr: '', labelEn: '', pricePiasters: 3500 }] },
  { id: 'dr-1', categoryId: 'drinks', nameAr: 'بيبسي', nameEn: 'Pepsi', available: true, pendingEdit: false, sortOrder: 12, variants: [{ id: 'dr-1-v', labelAr: '', labelEn: '', pricePiasters: 1500 }] },
  { id: 'dr-2', categoryId: 'drinks', nameAr: 'عصير مانجا', nameEn: 'Mango juice', available: false, pendingEdit: false, sortOrder: 13, variants: [{ id: 'dr-2-v', labelAr: '', labelEn: '', pricePiasters: 2500 }] },
  { id: 'ds-1', categoryId: 'desserts', nameAr: 'أم علي', nameEn: 'Om Ali', available: true, pendingEdit: false, sortOrder: 14, variants: [{ id: 'ds-1-v', labelAr: '', labelEn: '', pricePiasters: 4000 }] },
];

// Choices for two demo items, so the choices editor opens on something real:
// one add-on group with an option switched off, and one group that is a single
// answer with a minimum, which is the shape a size would take if it were not a
// variant.
const OPTION_SEED: Record<string, ItemOptionGroup[]> = {
  'sh-2': [
    {
      nameAr: 'إضافات',
      nameEn: 'Add-ons',
      kind: 'extra',
      minSelect: 0,
      maxSelect: 3,
      options: [
        { nameAr: 'جبنة زيادة', nameEn: 'Extra cheese', pricePiasters: 500, available: true },
        { nameAr: 'طحينة زيادة', nameEn: 'Extra tahini', pricePiasters: 300, available: false },
        { nameAr: 'بطاطس جوه', nameEn: 'Fries inside', pricePiasters: 700, available: true },
      ],
    },
    {
      nameAr: 'العيش',
      nameEn: 'Bread',
      kind: 'choice',
      minSelect: 1,
      maxSelect: 1,
      options: [
        { nameAr: 'عيش بلدي', nameEn: 'Baladi bread', pricePiasters: 0, available: true },
        { nameAr: 'عيش صاج', nameEn: 'Saj bread', pricePiasters: 200, available: true },
      ],
    },
  ],
  'gr-2': [
    {
      nameAr: 'الصوص',
      nameEn: 'Sauce',
      kind: 'choice',
      minSelect: 0,
      maxSelect: 1,
      options: [
        { nameAr: 'صوص حار', nameEn: 'Hot sauce', pricePiasters: 0, available: true },
        { nameAr: 'صوص ثوم', nameEn: 'Garlic sauce', pricePiasters: 0, available: true },
      ],
    },
  ],
};

function fold(text: string): string {
  return text.trim().toLowerCase().replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي');
}

export function createFixtureMenuRepository(): MenuRepository {
  let items: MenuItem[] = ITEMS.map((item) => ({
    ...item,
    needsPreparation: true,
    imageKey: '',
    pendingPhotoKey: '',
    pendingPhotoRemoved: false,
    // the demo menu is all plain items, as it was before weight existed
    soldByWeight: false,
    pricePerKgPiasters: null,
    weightGrams: [],
  }));
  const options: Record<string, ItemOptionGroup[]> = JSON.parse(JSON.stringify(OPTION_SEED));
  return {
    async categories() {
      return CATEGORIES;
    },
    async page({ categoryId, query, cursor, limit }) {
      const word = fold(query);
      const matching = items.filter(
        (item) =>
          (categoryId === null || item.categoryId === categoryId) &&
          (word === '' || fold(item.nameAr).includes(word) || fold(item.nameEn).includes(word)),
      );
      const after = cursor ? matching.findIndex((item) => item.id === cursor.id) + 1 : 0;
      const size = limit ?? MENU_PAGE_SIZE;
      return { items: matching.slice(after, after + size), total: matching.length };
    },
    async setAvailability(itemId, available) {
      items = items.map((item) => (item.id === itemId ? { ...item, available } : item));
    },
    async setItemPhoto(itemId, key) {
      // live at once, the way 0194 writes it: nothing waits for an approval
      items = items.map((item) => (item.id === itemId ? { ...item, imageKey: key ?? '' } : item));
      return key ?? '';
    },
    async submitItemEdit(_vendorId, edit: ItemEdit) {
      if (items.some((item) => item.id === edit.itemId && item.pendingEdit)) {
        throw new MenuError('alreadyPending');
      }
      items = items.map((item) =>
        item.id === edit.itemId
          ? {
              ...item,
              pendingEdit: true,
              pendingCategoryId: edit.kind === 'move' ? edit.categoryId : null,
            }
          : item,
      );
    },
    async itemOptions(itemId) {
      return options[itemId] ?? [];
    },
    async submitCategoryRename() {
      // the demo writes nothing: the real door queues a pending category_edits row
    },
    async requestSectionRemoval() {
      // the demo writes nothing: the real door queues a pending category_edits row
    },
    async pendingNewItems() {
      // the demo writes nothing, so nothing is ever waiting for an approval
      return [];
    },
    async optionsEditState(itemId) {
      return items.some((item) => item.id === itemId && item.pendingEdit) ? 'pending' : 'none';
    },
    async submitItemOptions(itemId, groups, expected) {
      void expected;
      if (items.some((item) => item.id === itemId && item.pendingEdit)) {
        throw new MenuError('alreadyPending');
      }
      // the demo waits for an approval exactly as the real queue does: the live
      // choices stay as they are and the item shows a change waiting
      void groups;
      items = items.map((item) => (item.id === itemId ? { ...item, pendingEdit: true } : item));
    },
  };
}
