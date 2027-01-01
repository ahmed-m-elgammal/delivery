import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import {
  parsePricePiasters,
  previewImport,
} from '../src/features/menu-import/domain/importRows.ts';
import { templateCsv } from '../src/features/menu-import/domain/template.ts';

test('csv: commas, quotes, line breaks inside quotes, BOM, blank lines', () => {
  const rows = parseDelimited('\uFEFFa,b\r\n"x, y","say ""hi"""\r\n\r\n"two\nlines",z\r\n');
  assert.deepEqual(rows, [
    ['a', 'b'],
    ['x, y', 'say "hi"'],
    [''],
    ['two\nlines', 'z'],
  ]);
});

test('csv: a Windows line break inside a quoted cell leaves no stray return', () => {
  assert.deepEqual(parseDelimited('a,b\r\n"two\r\nlines",z'), [['a', 'b'], ['two\nlines', 'z']]);
});

test('csv: the separator comes from the first line with content', () => {
  assert.deepEqual(parseDelimited('\n\na\tb\n1\t2'), [[''], [''], ['a', 'b'], ['1', '2']]);
});

test('csv: Excel paste is tab separated, Arabic regions save semicolons', () => {
  assert.deepEqual(parseDelimited('a\tb\n1\t2'), [['a', 'b'], ['1', '2']]);
  assert.deepEqual(parseDelimited('a;b\n1;2'), [['a', 'b'], ['1', '2']]);
});

test('price: pounds to piasters, any digits, decimal comma, thousands', () => {
  assert.equal(parsePricePiasters('45'), 4500);
  assert.equal(parsePricePiasters('45.5'), 4550);
  assert.equal(parsePricePiasters('45,5'), 4550);
  assert.equal(parsePricePiasters('٤٥٫٥٠'), 4550);
  assert.equal(parsePricePiasters('1,250.50'), 125050);
  assert.equal(parsePricePiasters('45 جنيه'), 4500);
  assert.equal(parsePricePiasters('45 EGP'), 4500);
  assert.equal(parsePricePiasters('LE 220'), 22000);
  assert.equal(parsePricePiasters('LE220'), 22000);
  assert.equal(parsePricePiasters('45 L.E.'), 4500);
  assert.equal(parsePricePiasters('ج.م 100'), 10000);
  assert.equal(parsePricePiasters('جنيه 100'), 10000);
  assert.equal(parsePricePiasters('EGP 45'), 4500);
  assert.equal(parsePricePiasters('£100'), 10000);
  assert.equal(parsePricePiasters('100/-'), 10000);
  assert.equal(parsePricePiasters('100-'), 10000);
  assert.equal(parsePricePiasters('-'), null);
  assert.equal(parsePricePiasters('LE'), null);
  assert.equal(parsePricePiasters('abc'), null);
  assert.equal(parsePricePiasters('4.555'), null);
  assert.equal(parsePricePiasters('-5'), null);
  assert.equal(parsePricePiasters(''), null);
});

const header = 'name_ar,name_en,category,price,in_stock,photo\n';
// a picture the platform stored for a shop: the only shape the approve step
// accepts (photoRef.ts). A file name from the sheet is refused before queueing.
const KEY = 'menus/8f0c1f5c-0e33-4f0b-9a57-1f0d1d5e6a01/2b6a5b9e-3f2b-4a41-9d33-8c1f0a7b5d22.webp';

test('preview: a good sheet gives items in piasters with stock and photo ref', () => {
  const preview = previewImport(
    parseDelimited(`${header}شاورما,Shawarma,Sandwiches,45,yes,${KEY}\n,Fries,Sides,35,no,`),
  );
  assert.equal(preview.headerOk, true);
  assert.equal(preview.validCount, 2);
  assert.equal(preview.errorCount, 0);
  assert.deepEqual(preview.rows[0]?.item, {
    line: 2,
    nameAr: 'شاورما',
    nameEn: 'Shawarma',
    category: 'Sandwiches',
    size: '',
    pricePiasters: 4500,
    available: true,
    photoRef: KEY,
  });
  assert.equal(preview.rows[1]?.item?.available, false);
  assert.equal(preview.rows[1]?.item?.photoRef, null);
});

test('preview: row errors carry the spreadsheet line and a code', () => {
  const preview = previewImport(
    parseDelimited(`${header},,Sides,10,,\nRice,,,20,,\nTea,,Drinks,,,\nJuice,,Drinks,x,,\nCola,,Drinks,5,maybe,`),
  );
  assert.deepEqual(
    preview.rows.map((row) => [row.line, row.errors]),
    [
      [2, ['nameMissing']],
      [3, ['categoryMissing']],
      [4, ['priceMissing']],
      [5, ['priceInvalid']],
      [6, ['inStockInvalid']],
    ],
  );
  assert.equal(preview.validCount, 0);
  assert.equal(preview.errorCount, 5);
});

test('preview: the same item twice is flagged, spelling variants count as the same', () => {
  const preview = previewImport(
    parseDelimited(`${header}أرز,,Sides,30,,\nارز,,Sides,30,,\nأرز,,Mains,30,,`),
  );
  assert.deepEqual(
    preview.rows.map((row) => row.errors),
    [[], ['duplicate'], []],
  );
});

test('preview: a tab sheet that starts with an empty row still finds its header', () => {
  const preview = previewImport(parseDelimited('\nname\tcategory\tprice\nTea\tDrinks\t10'));
  assert.equal(preview.headerOk, true);
  assert.equal(preview.validCount, 1);
});

test('preview: blank rows and a blank first row do not shift line numbers', () => {
  const preview = previewImport(
    parseDelimited(`\n${header}Rice,,Sides,30,,\n\n,,,,,\nTea,,Drinks,x,,\n\n`),
  );
  assert.deepEqual(
    preview.rows.map((row) => [row.line, row.errors.length]),
    [
      [3, 0],
      [6, 1],
    ],
  );
});

test('preview: one name column goes to Arabic or English by its letters', () => {
  const preview = previewImport(parseDelimited('الاسم,القسم,السعر\nشاي,مشروبات,10\n'));
  assert.equal(preview.rows[0]?.item?.nameAr, 'شاي');
  assert.equal(preview.rows[0]?.item?.nameEn, '');
  const english = previewImport(parseDelimited('name,category,price\nTea,Drinks,10'));
  assert.equal(english.rows[0]?.item?.nameEn, 'Tea');
  assert.equal(english.rows[0]?.item?.nameAr, '');
});

test('preview: a sheet with no category column is rejected, not shown as all broken', () => {
  assert.equal(previewImport(parseDelimited('name,price\nTea,10')).headerOk, false);
});

test('preview: Arabic headers and a missing in_stock column work', () => {
  const preview = previewImport(parseDelimited('الاسم بالعربي\tالقسم\tالسعر\nشاي\tمشروبات\t١٠'));
  assert.equal(preview.headerOk, true);
  assert.equal(preview.rows[0]?.item?.pricePiasters, 1000);
  assert.equal(preview.rows[0]?.item?.available, true);
});

test('preview: a sheet without name and price columns is rejected as a whole', () => {
  const preview = previewImport(parseDelimited('foo,bar\n1,2'));
  assert.equal(preview.headerOk, false);
  assert.equal(preview.rows.length, 0);
});

test('the template reads back through the importer', () => {
  const preview = previewImport(parseDelimited(templateCsv()));
  assert.equal(preview.headerOk, true);
  assert.equal(preview.validCount, 3);
  assert.equal(preview.errorCount, 0);
  assert.equal(templateCsv().startsWith('\uFEFF'), true);
});

const sizedHeader = 'name_ar,name_en,category,size,price,in_stock,photo\n';

test('sizes: rows with the same name and category become one item with a variant per row', () => {
  const preview = previewImport(
    parseDelimited(
      `${sizedHeader}فتة شاورما,,الفتات,وسط,125,,\nفتة شاورما,,الفتات,كبير,150,,${KEY}\nتومية,,المقبلات,,10,,\nBox,,Combos,250 g,40,no,\nBox,,Combos,500 g,70,,`,
    ),
  );
  assert.equal(preview.errorCount, 0);
  assert.equal(preview.validCount, 5);
  assert.equal(preview.products.length, 3);
  const [fatta, tomia, box] = preview.products;
  assert.deepEqual(fatta?.variants.map((v) => [v.size, v.pricePiasters]), [['وسط', 12500], ['كبير', 15000]]);
  assert.equal(fatta?.photoRef, KEY);
  assert.deepEqual(tomia?.variants.map((v) => v.size), ['']);
  assert.deepEqual(box?.variants.map((v) => v.available), [false, true]);
});

test('sizes: spelling variants of a name still group, same size twice is a duplicate', () => {
  const preview = previewImport(
    parseDelimited(`${sizedHeader}أرز,,Sides,M,30,,\nارز,,Sides,L,40,,\nأرز,,Sides,M,31,,`),
  );
  assert.deepEqual(preview.rows.map((row) => row.errors), [[], [], ['duplicate']]);
  assert.equal(preview.products.length, 1);
  assert.equal(preview.products[0]?.variants.length, 2);
});

test('sizes: a row with no size beside sized rows of the same item is flagged', () => {
  const preview = previewImport(
    parseDelimited(`${sizedHeader}Pizza,,Mains,M,100,,\nPizza,,Mains,,120,,\nPizza,,Mains,L,150,,`),
  );
  assert.deepEqual(preview.rows.map((row) => row.errors), [[], ['sizeMissing'], []]);
  assert.equal(preview.validCount, 2);
  assert.equal(preview.errorCount, 1);
  assert.equal(preview.products[0]?.variants.length, 2);
});

test('sizes: a sheet without a size column imports exactly as before', () => {
  const preview = previewImport(parseDelimited(`${header}Tea,,Drinks,10,,\nTea,,Mains,12,,`));
  assert.equal(preview.products.length, 2);
  assert.ok(preview.products.every((product) => product.variants[0]?.size === ''));
});

test('template: has a size column and round-trips with one sized example item', () => {
  const preview = previewImport(parseDelimited(templateCsv()));
  assert.equal(preview.errorCount, 0);
  assert.equal(preview.products.length, 2);
  assert.equal(preview.products[1]?.variants.length, 2);
});
