// The library sheet as a vendor reads it: the real component, the real
// dictionaries, one language at a time. What is checked is what a shopkeeper
// sees - the title, the search box, the shelves, a product with both its names,
// the line that says three letters start the search, and the way back from each
// state - plus the one structural rule that cannot be seen in a string: nothing
// in this stylesheet is pinned to a side, so Arabic and English lay out the
// same.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderScreen, textOf } = await import('./harness/render.ts');
const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { LibrarySheet, LibraryOpenButton } = await import(
  '../src/features/item-library/presentation/components/LibrarySheet.tsx'
);
type State = import('../src/features/item-library/presentation/useItemLibrary.ts').ItemLibraryState;
type Product = import('../src/features/item-library/domain/library.ts').LibraryProduct;

const noop = () => undefined;

const cheese = (over: Partial<Product> = {}): Product => ({
  id: 'lib-LIB-000117',
  code: 'LIB-000117',
  nameAr: 'جبنة رومي قديمة',
  nameEn: 'Aged romi cheese',
  photoKey: 'library/0d9a5c1e-0000-4000-8000-000000000117/0d9a5c1e-1111-4000-8000-000000000117.webp',
  sectionAr: 'أجبان',
  sectionEn: 'Cheese',
  sortKey: 'جبنه رومي قديمه aged romi cheese',
  ...over,
});

const milk = cheese({
  id: 'lib-LIB-000121',
  code: 'LIB-000121',
  nameAr: 'لبن جهينة ١ لتر',
  nameEn: 'Juhayna milk 1 L',
  photoKey: '',
  sectionAr: 'حليب وزبادي',
  sectionEn: 'Milk & yogurt',
});

function state(over: Partial<State> = {}): State {
  return {
    open: true,
    query: '',
    sectionId: null,
    sections: [
      { id: 'sec-cheese', nameAr: 'أجبان', nameEn: 'Cheese' },
      { id: 'sec-dairy', nameAr: 'حليب وزبادي', nameEn: 'Milk & yogurt' },
    ],
    products: [cheese(), milk],
    status: 'ready',
    more: true,
    loadingMore: false,
    tooShort: false,
    notAllowed: false,
    openLibrary: noop,
    closeLibrary: noop,
    setQuery: noop,
    chooseSection: noop,
    loadMore: noop,
    retry: noop,
    ...over,
  };
}

const sheet = (over: Partial<State>, locale: 'ar' | 'en') =>
  renderScreen(createElement(LibrarySheet, { state: state(over) }), locale);

/** The markup itself, for the questions a visible-text render cannot answer. */
const markup = (over: Partial<State>, locale: 'ar' | 'en' = 'ar') =>
  renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(LibrarySheet, { state: state(over) }),
    }),
  );

test('the sheet opens with a search box, the shelves and the products, in Arabic', () => {
  const text = sheet({}, 'ar');
  assert.match(text, /مكتبة الأصناف/, 'the sheet says what it is');
  assert.match(text, /دوّر على الصنف بالعربي أو بالإنجليزي/, 'and how to use it');
  assert.match(text, /كل الأقسام/, 'the shelves start with all of them');
  assert.match(text, /الأقسام/, 'and the row names itself for a screen reader');
  assert.match(text, /جبنة رومي قديمة/, 'a product reads in Arabic');
  assert.match(text, /Aged romi cheese/, 'and carries its English name under it');
  assert.match(text, /أجبان/, 'with the shelf it sits on');
  assert.match(text, /هات أصناف تانية/, 'and a way to the next page');
});

test('the same sheet in English, in English words', () => {
  const text = sheet({}, 'en');
  assert.match(text, /Item library/);
  assert.match(text, /Search a product in Arabic or English, or pick a shelf/);
  assert.match(text, /All shelves/);
  assert.match(text, /Aged romi cheese/);
  assert.match(text, /جبنة رومي قديمة/, 'the Arabic name is still there, in English');
  assert.match(text, /Show more/);
});

test('a product with no picture draws a placeholder tile, never a broken image', () => {
  const html = markup({});
  // this build has no gateway address, so neither card can fetch a picture: the
  // tile is drawn instead, and an <img> pointing nowhere is not
  assert.equal(html.includes('<img'), false);
  assert.equal((html.match(/photoEmpty/g) ?? []).length, 2);
  const text = textOf(html);
  assert.equal((text.match(/جبنة رومي قديمة/g) ?? []).length, 1);
  assert.match(text, /لبن جهينة ١ لتر/);
});

test('one or two letters are said out loud, and nothing is asked for', () => {
  const text = sheet({ query: 'جب', tooShort: true }, 'ar');
  assert.match(text, /اكتب ٣ حروف على الأقل عشان نبدأ ندور/);
  // and the next-page button is not offered while the box is short
  assert.equal(/هات أصناف تانية/.test(text), false);

  const english = sheet({ query: 'ch', tooShort: true }, 'en');
  assert.match(english, /Type at least 3 letters and the search starts/);
});

test('each state has a way out: nothing found, a failure, and a refusal', () => {
  assert.match(sheet({ products: [], more: false }, 'ar'), /مفيش صنف بالاسم ده/);
  assert.match(sheet({ status: 'error', products: [] }, 'ar'), /المكتبة ماتحملتش/);
  assert.match(sheet({ status: 'error', products: [] }, 'ar'), /جرب تاني/, 'and a retry button');
  assert.match(sheet({ status: 'loading', products: [] }, 'en'), /Loading the products/);
  const refused = sheet({ status: 'error', notAllowed: true, products: [] }, 'ar');
  assert.match(refused, /الحساب ده مش تابع لمحل/);
  assert.equal(/المكتبة ماتحملتش/.test(refused), false, 'a refusal is not a network failure');
});

test('the way in sits beside the menu’s own add buttons, in both languages', () => {
  assert.match(renderScreen(createElement(LibraryOpenButton, { onOpen: noop }), 'ar'), /ضيف من المكتبة/);
  assert.match(renderScreen(createElement(LibraryOpenButton, { onOpen: noop }), 'en'), /Add from the library/);
});

test('the sheet is a dialog, and its stylesheet has no side to it', () => {
  const html = markup({});
  assert.match(html, /aria-modal="true"/);
  assert.match(html, /role="dialog"/);
  const css = readFileSync('src/features/item-library/presentation/components/library.module.css', 'utf8')
    // the comments explain the rule and are allowed to say the words
    .replace(/\/\*[\s\S]*?\*\//g, '');
  for (const side of ['left', 'right']) {
    assert.equal(
      new RegExp(`(^|[^-a-z])${side}\\s*:`).test(css),
      false,
      `a physical ${side} in a stylesheet breaks the other language`,
    );
  }
  assert.match(css, /padding-inline|inset-inline|margin-inline/, 'and it does use the logical ones');
});
