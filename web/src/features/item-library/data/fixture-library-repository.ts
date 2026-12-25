// Demo build only (no Supabase config): a library of a few dozen real-shaped
// products on the real shelves, so the screen renders and every state can be
// looked at. A configured build never reads this file (see ./index.ts).
//
// The shelves and their names are the import's own (tools/item_library/
// sections_map.py), so the chips in the demo are the 41 chips a vendor sees.
import { foldMenuText } from '@/features/menu/domain/menu.ts';
import {
  LIBRARY_PAGE_SIZE,
  type LibraryProduct,
  type LibrarySection,
} from '../domain/library.ts';
import { LibraryError, type LibraryPage, type LibraryQuery, type LibraryRepository } from './library-repository.ts';

const SHELVES: Array<[code: string, ar: string, en: string]> = [
  ['water_soft', 'مياه ومشروبات غازية', 'Water & soft drinks'],
  ['juice', 'عصائر', 'Juices'],
  ['tea', 'شاي', 'Tea'],
  ['coffee', 'قهوة', 'Coffee'],
  ['instant', 'مشروبات سريعة التحضير وطاقة', 'Instant & energy drinks'],
  ['herbal', 'أعشاب ومشروبات ساخنة', 'Herbal drinks & infusions'],
  ['biscuit', 'بسكويت', 'Biscuits'],
  ['chips', 'مقرمشات وشيبسي', 'Chips & crackers'],
  ['chocolate', 'شوكولاتة', 'Chocolate'],
  ['candy', 'حلويات وسكاكر', 'Candy & sweets'],
  ['cake', 'كيك وحلويات مغلفة', 'Packaged cakes'],
  ['bakery', 'مخبوزات وتوست', 'Bread & toast'],
  ['icecream', 'آيس كريم', 'Ice cream'],
  ['nuts', 'مكسرات وتسالي', 'Nuts & seeds'],
  ['dates', 'تمور', 'Dates'],
  ['honey', 'عسل ومربى وحلاوة', 'Honey, jam & halva'],
  ['pasta', 'مكرونة ونودلز', 'Pasta & noodles'],
  ['rice', 'أرز وحبوب', 'Rice & grains'],
  ['legumes', 'بقوليات', 'Legumes & pulses'],
  ['flour', 'دقيق ومستلزمات حلويات', 'Flour & baking supplies'],
  ['oil', 'زيوت', 'Cooking oils'],
  ['sauce', 'صلصات وكاتشب', 'Sauces & ketchup'],
  ['spices', 'بهارات وتوابل', 'Spices & seasoning'],
  ['canned', 'معلبات', 'Canned food'],
  ['frozen', 'مجمدات', 'Frozen food'],
  ['meat', 'لحوم ومصنعات', 'Processed meat & poultry'],
  ['dairy_milk', 'حليب وزبادي', 'Milk & yogurt'],
  ['cheese', 'أجبان', 'Cheese'],
  ['butter', 'زبدة وسمن', 'Butter & ghee'],
  ['eggs', 'بيض', 'Eggs'],
  ['detergent', 'منظفات', 'Detergents'],
  ['paper', 'ورقيات ومناديل', 'Paper & tissues'],
  ['household', 'أدوات منزلية', 'Household goods'],
  ['personal', 'عناية شخصية', 'Personal care'],
  ['baby', 'حفاضات ومستلزمات أطفال', 'Baby & feminine care'],
  ['pets', 'مستلزمات حيوانات', 'Pet supplies'],
  ['stationery', 'أدوات مدرسية', 'Stationery'],
  ['cosmetics', 'تجميل', 'Cosmetics & beauty'],
  ['medical', 'مستلزمات طبية ومكملات', 'Medical & supplements'],
  ['offers', 'عروض', 'Offers'],
  ['misc', 'متنوع', 'Various'],
];

// code, Arabic, English ('' where the source had none), shelf
const PRODUCTS: Array<[string, string, string, string]> = [
  ['LIB-000101', 'مياه نستله ٦٠٠ مل', 'Nestle water 600 ml', 'water_soft'],
  ['LIB-000102', 'بيبسي ١ لتر', 'Pepsi 1 L', 'water_soft'],
  ['LIB-000103', 'شويبس تفاح ١ لتر', 'Schweppes apple 1 L', 'water_soft'],
  ['LIB-000104', 'عصير جهينة مانجا ١ لتر', 'Juhayna mango juice 1 L', 'juice'],
  ['LIB-000105', 'عصير بيتي كوكتيل ١ لتر', 'Betty cocktail juice 1 L', 'juice'],
  ['LIB-000106', 'شاي العروسة ٢٥٠ جم', 'El Arosa tea 250 g', 'tea'],
  ['LIB-000107', 'نسكافيه جولد ٢٠٠ جم', 'Nescafe Gold 200 g', 'coffee'],
  ['LIB-000108', 'قهوة محوجة ٢٥٠ جم', 'Spiced coffee 250 g', 'coffee'],
  ['LIB-000109', 'بسكويت أولكر شاي', 'Ulker tea biscuit', 'biscuit'],
  ['LIB-000110', 'ويفر شوكولاتة ٤٨ جم', 'Chocolate wafer 48 g', 'biscuit'],
  ['LIB-000111', 'شيبسي بالملح ٦٠ جم', 'Chipsy salt 60 g', 'chips'],
  ['LIB-000112', 'فيشار ميكروويف', 'Microwave popcorn', 'chips'],
  ['LIB-000113', 'شوكولاتة كيت كات', 'Kit Kat chocolate', 'chocolate'],
  ['LIB-000114', 'شوكولاتة جالاكسي', 'Galaxy chocolate', 'chocolate'],
  ['LIB-000115', 'عيش توست ريتش بيك', 'Rich Bake toast', 'bakery'],
  ['LIB-000116', 'خبز فينو ٥ قطع', 'Fino bread 5 pieces', 'bakery'],
  ['LIB-000117', 'جبنة رومي قديمة', 'Aged romi cheese', 'cheese'],
  ['LIB-000118', 'جبنة بيضاء براميلي', 'Baramili white cheese', 'cheese'],
  ['LIB-000119', 'جبنة شيدر شرائح', 'Cheddar cheese slices', 'cheese'],
  ['LIB-000120', 'جبنة موتزاريلا ٤٠٠ جم', 'Mozzarella 400 g', 'cheese'],
  ['LIB-000121', 'لبن جهينة ١ لتر', 'Juhayna milk 1 L', 'dairy_milk'],
  ['LIB-000122', 'زبادي المراعي ١٧٠ جم', 'Almarai yogurt 170 g', 'dairy_milk'],
  ['LIB-000123', 'لبن رايب ٨٥٠ مل', 'Rayeb milk 850 ml', 'dairy_milk'],
  ['LIB-000124', 'زبدة فلورا ٢٥٠ جم', 'Flora butter 250 g', 'butter'],
  ['LIB-000125', 'بيض بلدي ٣٠ بيضة', 'Baladi eggs 30', 'eggs'],
  ['LIB-000126', 'عسل نحل النحلة ٥٠٠ جم', 'El Nahla honey 500 g', 'honey'],
  ['LIB-000127', 'مربى مشمش ٤٥٠ جم', 'Apricot jam 450 g', 'honey'],
  ['LIB-000128', 'أرز مصري ١ كجم', 'Egyptian rice 1 kg', 'rice'],
  ['LIB-000129', 'شوفان كويكر ٥٠٠ جم', 'Quaker oats 500 g', 'rice'],
  ['LIB-000130', 'مكرونة إيطالية ٤٠٠ جم', 'Italian pasta 400 g', 'pasta'],
  ['LIB-000131', 'عدس أصفر ٥٠٠ جم', 'Yellow lentils 500 g', 'legumes'],
  ['LIB-000132', 'زيت عافية ١ لتر', 'Afia oil 1 L', 'oil'],
  ['LIB-000133', 'صلصة طماطم هاينز', 'Heinz tomato sauce', 'sauce'],
  ['LIB-000134', 'تونة صن شاين ١٤٠ جم', 'Sunshine tuna 140 g', 'canned'],
  ['LIB-000135', 'بطاطس مجمدة مكعبات', 'Frozen potato cubes', 'frozen'],
  ['LIB-000136', 'لانشون حلواني ٢٥٠ جم', 'Halwani luncheon 250 g', 'meat'],
  ['LIB-000137', 'مناديل فاين ٥ علب', 'Fine tissues 5 packs', 'paper'],
  ['LIB-000138', 'برسيل جل ٢ لتر', 'Persil gel 2 L', 'detergent'],
  ['LIB-000139', 'شامبو هيد اند شولدرز', 'Head & Shoulders shampoo', 'personal'],
  ['LIB-000140', 'حفاضات بامبرز مقاس ٣', 'Pampers size 3', 'baby'],
  ['LIB-000141', 'ملح طعام ١ كجم', '', 'spices'],
  ['LIB-000142', 'فيتامين سي ١٠٠٠', '', 'medical'],
  ['LIB-000143', 'كشكول ٦٠ ورقة', 'Notebook 60 sheets', 'stationery'],
];

function photoKeyFor(code: string): string {
  // the shape the import writes (0326): library/<product uuid>/<photo uuid>.webp
  const n = code.slice(-3);
  return `library/0d9a5c1e-0000-4000-8000-0000000000${n}/`
    + `0d9a5c1e-1111-4000-8000-0000000000${n}.webp`;
}

function seed(): LibraryProduct[] {
  const shelves = new Map(SHELVES.map(([code, ar, en], index) => [code, { ar, en, index }]));
  return PRODUCTS.map(([code, nameAr, nameEn, shelf]) => {
    const section = shelves.get(shelf);
    return {
      id: `lib-${code}`,
      code,
      nameAr,
      nameEn,
      photoKey: photoKeyFor(code),
      sectionAr: section?.ar ?? '',
      sectionEn: section?.en ?? '',
      // a demo hint in the shape the real one has: whole piasters, and a
      // number a price field can open on
      priceHint: Math.round((1500 + ((Number(code.slice(-3)) * 137) % 9000)) / 50) * 50,
      sortKey: foldMenuText(`${nameAr} ${nameEn}`),
    };
  }).sort((a, b) => (a.sortKey === b.sortKey ? a.code.localeCompare(b.code) : a.sortKey < b.sortKey ? -1 : 1));
}

export function createFixtureLibraryRepository(): LibraryRepository {
  const products = seed();
  // what this demo session has already sent for approval, so a second tap
  // answers the same way the real door does
  const queued = new Set<string>();
  const sections: LibrarySection[] = SHELVES.map(([, ar, en], index) => ({
    id: `sec-${index}`,
    nameAr: ar,
    nameEn: en,
  }));
  const sectionNameById = new Map<string, { ar: string; en: string }>(
    SHELVES.map(([, ar, en], index) => [`sec-${index}`, { ar, en }]),
  );

  return {
    // the demo build always has a library: it is the fixture itself
    async probe() {
      return true;
    },

    async sections() {
      return sections;
    },

    async page({ query, sectionId, cursor }: LibraryQuery): Promise<LibraryPage> {
      const key = foldMenuText(query);
      // a shelf this build does not know answers with no products rather than
      // with the whole library
      const shelf = sectionId === null ? null : (sectionNameById.get(sectionId) ?? { ar: '', en: '' });
      // the words of both names, the way the words table holds them (0330): a
      // prefix of any word matches, and the start of the whole name is only one
      // of those words
      const wordsOf = (product: LibraryProduct) =>
        foldMenuText(`${product.nameAr} ${product.nameEn}`).split(/\s+/).filter((word) => word !== '');
      // every word typed has to find a word of the product: two words are two
      // words, and a product that carries only one of them is not the answer
      const typed = key.split(/\s+/).filter((word) => word !== '');
      const matched = products.filter((product) => {
        const onShelf = shelf === null || product.sectionAr === shelf.ar;
        if (!onShelf) return false;
        if (typed.length === 0) return true;
        const words = wordsOf(product);
        return typed.every((word) => words.some((candidate) => candidate.startsWith(word)));
      });
      const after =
        cursor === null
          ? matched
          : matched.filter(
              (product) =>
                product.sortKey > cursor.sortKey ||
                (product.sortKey === cursor.sortKey && product.code > cursor.code),
            );
      const page = after.slice(0, LIBRARY_PAGE_SIZE);
      return { products: page, more: after.length > LIBRARY_PAGE_SIZE };
    },

    async add(_vendorId, code, pricePiasters) {
      if (!products.some((product) => product.code === code)) throw new LibraryError('unknown');
      if (pricePiasters < 0) throw new LibraryError('priceBad');
      if (queued.has(code)) throw new LibraryError('alreadyPending');
      queued.add(code);
    },
  };
}
