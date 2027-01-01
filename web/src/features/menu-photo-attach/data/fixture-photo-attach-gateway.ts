// Demo build only (no Supabase config): a small shop and an in-memory bucket, so
// the screen renders and every refusal can be looked at. A configured build never
// reads this file (see ./index.ts).
//
// QA's note on the approvals screen is the reason this is not four happy rows: a
// fixture that only shows what works hides the states that break, and three of
// them had been broken before anyone saw them. The sample map below therefore
// carries one row for each way this screen can say no.
import type { ShopCategory, ShopItem } from '../domain/attachRows';
import type { PhotoAttachGateway } from './attach-gateway';

/** A uuid, because the key shape the screen checks is the gateway's own. */
const SHOP = '00000000-0000-4000-8000-000000000000';
const OTHER = '00000000-0000-4000-8000-0000000000ff';
const key = (id: string, shop = SHOP) => `menus/${shop}/${id}-0000-4000-8000-000000000000.webp`;

const CATEGORIES: ShopCategory[] = [
  { id: 'fx-beauty', nameEn: 'Beauty & Cosmetics', nameAr: 'تجميل' },
  { id: 'fx-vitamins', nameEn: 'Vitamins', nameAr: 'فيتامينات' },
];

const ITEMS: ShopItem[] = [
  { id: 'fx-1', nameEn: 'Eva Shampoo 250ml', nameAr: '', categoryId: 'fx-beauty', imageKey: '' },
  { id: 'fx-2', nameEn: 'Vitamin C 1000mg', nameAr: '', categoryId: 'fx-vitamins', imageKey: '' },
  { id: 'fx-3', nameEn: 'Already Set Cream', nameAr: '', categoryId: 'fx-beauty', imageKey: key('11111111') },
  // two items with one name and one category: the row that names them is refused
  { id: 'fx-4', nameEn: 'Twin Item', nameAr: '', categoryId: 'fx-beauty', imageKey: '' },
  { id: 'fx-5', nameEn: 'Twin Item', nameAr: '', categoryId: 'fx-beauty', imageKey: '' },
  // already on the exact picture its row names: nothing to write
  { id: 'fx-6', nameEn: 'Same Picture Cream', nameAr: '', categoryId: 'fx-beauty', imageKey: key('eeeeeeee') },
];

/** What the bucket holds. The vitamin key is deliberately absent. */
const BUCKET = new Set([key('aaaaaaaa'), key('11111111'), key('bbbbbbbb'), key('cccccccc'), key('eeeeeeee')]);

/** One row for each answer the screen can give, so the demo build shows them all. */
const SAMPLE = [
  'name_en,category,photo',
  `Eva Shampoo 250ml,Beauty & Cosmetics,${key('aaaaaaaa')}`,
  `Vitamin C 1000mg,Vitamins,${key('dddddddd')}`,
  `Already Set Cream,Beauty & Cosmetics,${key('bbbbbbbb')}`,
  `Twin Item,Beauty & Cosmetics,${key('cccccccc')}`,
  `Nothing Like It,Beauty & Cosmetics,${key('aaaaaaaa')}`,
  `Eva Shampoo 250ml,Beauty & Cosmetics,${key('aaaaaaaa', OTHER)}`,
  `Same Picture Cream,Beauty & Cosmetics,${key('eeeeeeee')}`,
  `Vitamin C 1000mg,Vitamins,${key('aaaaaaaa')}`,
].join('\n');

export function createFixturePhotoAttachGateway(): PhotoAttachGateway {
  return {
    shopId: SHOP,
    async items() {
      return ITEMS.map((item) => ({ ...item }));
    },
    async categories() {
      return CATEGORIES.map((category) => ({ ...category }));
    },
    async checkKey(candidate) {
      return BUCKET.has(candidate) ? 'present' : 'absent';
    },
    async setPhoto(itemId, candidate) {
      const item = ITEMS.find((entry) => entry.id === itemId);
      if (item) item.imageKey = candidate;
      return candidate;
    },
    async sampleMap() {
      return { name: 'sample-photo-map.csv', text: SAMPLE };
    },
  };
}
