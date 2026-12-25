// The library as the screen reads it: three letters before a search is sent,
// 24 cards to a page, a shelf as a filter, and the fold that makes جبنه and
// جبنة one word. Driven against the demo library, which carries the real
// shelves and real-shaped products, so the rules are checked on rows a vendor
// would actually see.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import './harness/register.mjs';

const {
  LIBRARY_MIN_LETTERS,
  LIBRARY_PAGE_SIZE,
  cursorAfter,
  libraryName,
  libraryPhotoUrl,
  parseLibraryRow,
  queryLetters,
  searchReady,
} = await import('../src/features/item-library/domain/library.ts');
const { createFixtureLibraryRepository } = await import(
  '../src/features/item-library/data/fixture-library-repository.ts'
);
const { createSupabaseLibraryRepository } = await import(
  '../src/features/item-library/data/library-repository.ts'
);
type LibraryProduct = import('../src/features/item-library/domain/library.ts').LibraryProduct;

const library = createFixtureLibraryRepository();

const product = (over: Partial<LibraryProduct> = {}): LibraryProduct => ({
  id: 'lib-LIB-000117',
  code: 'LIB-000117',
  nameAr: 'جبنة رومي قديمة',
  nameEn: 'Aged romi cheese',
  photoKey: 'library/0d9a5c1e-0000-4000-8000-000000000117/0d9a5c1e-1111-4000-8000-000000000117.webp',
  sectionAr: 'أجبان',
  sectionEn: 'Cheese',
  priceHint: 32000,
  sortKey: 'جبنه رومي قديمه aged romi cheese',
  ...over,
});

test('a search is not sent on one or two letters', () => {
  assert.equal(LIBRARY_MIN_LETTERS, 3);
  assert.equal(searchReady('ج'), false);
  assert.equal(searchReady('جب'), false);
  assert.equal(searchReady('جبن'), true);
  assert.equal(searchReady('ch'), false);
  assert.equal(searchReady('che'), true);
  // the spaces a phone adds around a word are not letters
  assert.equal(queryLetters('  ج ب ن  '), 3);
  assert.equal(searchReady('  ج ب  '), false);
  // an empty box is a browse and not a search, so it is not this question
  assert.equal(searchReady(''), false);
});

test('a page is 24 cards, and the next page carries on from the last one', async () => {
  assert.equal(LIBRARY_PAGE_SIZE, 24);
  const first = await library.page({ query: '', sectionId: null, cursor: null });
  assert.equal(first.products.length, 24);
  assert.equal(first.more, true);

  const cursor = cursorAfter(first.products);
  assert.notEqual(cursor, null);
  const second = await library.page({ query: '', sectionId: null, cursor });
  assert.equal(second.more, false);
  const seen = new Set(first.products.map((row) => row.code));
  assert.equal(second.products.some((row) => seen.has(row.code)), false, 'no card is on two pages');
  assert.equal(first.products.length + second.products.length, 43, 'every product is reachable once');
  assert.equal(cursorAfter([]), null);
});

test('a search in Arabic finds the name whatever the spelling of the ta marbuta', async () => {
  const written = await library.page({ query: 'جبنة', sectionId: null, cursor: null });
  const typed = await library.page({ query: 'جبنه', sectionId: null, cursor: null });
  const codes = (page: { products: LibraryProduct[] }) => page.products.map((row) => row.code).sort();
  assert.deepEqual(codes(typed), codes(written));
  assert.deepEqual(codes(written), ['LIB-000117', 'LIB-000118', 'LIB-000119', 'LIB-000120']);
});

test('a search finds any word in a name, not only its first', async () => {
  const pepsi = await library.page({ query: 'pepsi', sectionId: null, cursor: null });
  assert.deepEqual(pepsi.products.map((row) => row.code), ['LIB-000102']);
  // the word a shopkeeper reads in the middle of the name finds it
  const middle = await library.page({ query: 'romi', sectionId: null, cursor: null });
  assert.deepEqual(middle.products.map((row) => row.code), ['LIB-000117']);
  const arabicMiddle = await library.page({ query: 'رومي', sectionId: null, cursor: null });
  assert.deepEqual(arabicMiddle.products.map((row) => row.code), ['LIB-000117']);
  // and it is still a prefix of a word: the middle of a word is a scan, so no
  const inside = await library.page({ query: 'ومي', sectionId: null, cursor: null });
  assert.deepEqual(inside.products, []);
});

test('a shelf narrows the list, and an unknown shelf answers with nothing', async () => {
  const shelves = await library.sections();
  assert.equal(shelves.length, 41);
  const cheese = shelves.find((section) => section.nameEn === 'Cheese');
  assert.notEqual(cheese, undefined);
  const onShelf = await library.page({ query: '', sectionId: cheese!.id, cursor: null });
  assert.equal(onShelf.products.length, 4);
  assert.equal(onShelf.products.every((row) => row.sectionAr === 'أجبان'), true);
  assert.equal(onShelf.more, false);

  const unknown = await library.page({ query: '', sectionId: 'sec-nope', cursor: null });
  assert.deepEqual(unknown.products, []);
});

test('a library picture is read from the gateway’s library route, or not at all', () => {
  const key = product().photoKey;
  assert.equal(
    libraryPhotoUrl(key, 'https://photos.test/'),
    'https://photos.test/library/0d9a5c1e-0000-4000-8000-000000000117/'
      + '0d9a5c1e-1111-4000-8000-000000000117.webp',
  );
  // no picture, or a build with no gateway: the card draws its placeholder
  assert.equal(libraryPhotoUrl('', 'https://photos.test'), null);
  assert.equal(libraryPhotoUrl(key, ''), null);
});

test('the add sends the code and the price, and a second tap is already pending', async () => {
  const demo = createFixtureLibraryRepository();
  await demo.add('vendor-1', 'LIB-000117', 4500);
  await assert.rejects(() => demo.add('vendor-1', 'LIB-000117', 5000), (error: unknown) => {
    return error instanceof Error && (error as { code?: string }).code === 'alreadyPending';
  });
  await assert.rejects(() => demo.add('vendor-1', 'LIB-999999', 4500), (error: unknown) => {
    return error instanceof Error && (error as { code?: string }).code === 'unknown';
  });
});

test('a product carries the library price hint, and it is a hint', () => {
  const parsed = parseLibraryRow({
    id: 'p1',
    code: 'LIB-000117',
    name: { ar: 'جبنة رومي قديمة', en: 'Aged romi cheese' },
    photo_key: null,
    section_name: { ar: 'أجبان', en: 'Cheese' },
    price_hint: '32000',
    sort_key: 'جبنه رومي قديمه aged romi cheese',
  });
  assert.equal(parsed.priceHint, 32000);
  const none = parseLibraryRow({
    id: 'p2',
    code: 'LIB-000141',
    name: { ar: 'ملح طعام ١ كجم' },
    photo_key: null,
    section_name: { ar: 'بهارات وتوابل', en: 'Spices & seasoning' },
    price_hint: null,
    sort_key: 'ملح طعام ١ كجم',
  });
  assert.equal(none.priceHint, null);
});

test('a row with no English name keeps its Arabic one and claims nothing else', () => {
  const parsed = parseLibraryRow({
    id: 'p1',
    code: 'LIB-000141',
    name: { ar: 'ملح طعام ١ كجم' },
    photo_key: null,
    section_name: { ar: 'بهارات وتوابل', en: 'Spices & seasoning' },
    price_hint: null,
    sort_key: 'ملح طعام ١ كجم',
  });
  assert.equal(parsed.nameAr, 'ملح طعام ١ كجم');
  assert.equal(parsed.nameEn, '');
  assert.equal(parsed.photoKey, '');
  assert.equal(parsed.sectionEn, 'Spices & seasoning');
  // and the name a card shows is never empty, in either language
  assert.equal(libraryName(parsed, 'ar'), 'ملح طعام ١ كجم');
  assert.equal(libraryName(parsed, 'en'), 'ملح طعام ١ كجم');
});

test('the probe answers "no library here" only when the database says so', async () => {
  // the one question it reads: does the function exist. Everything else - a
  // session, a network, a refusal - leaves the entry where it is.
  const client = (answer: { data?: unknown; error?: unknown }) =>
    ({ rpc: async () => answer }) as never;

  const absent = createSupabaseLibraryRepository(
    client({ error: { code: 'PGRST202', message: 'Could not find the function public.library_browse(p_after_code, p_after_key, p_limit, p_query, p_section)' } }),
  );
  assert.equal(await absent.probe(), false);

  const absent404 = createSupabaseLibraryRepository(
    client({ error: { code: '404', message: 'Not found' } }),
  );
  assert.equal(await absent404.probe(), false);

  const there = createSupabaseLibraryRepository(client({ data: [] }));
  assert.equal(await there.probe(), true);

  // a vendor whose session expired, or a caller the library refuses, still has
  // a library: hiding the entry would be the wrong answer to that
  const refused = createSupabaseLibraryRepository(
    client({ error: { code: '42501', message: 'library_browse:not_allowed' } }),
  );
  assert.equal(await refused.probe(), true);

  // the demo build is the library, so it always has one
  assert.equal(await library.probe(), true);
});
