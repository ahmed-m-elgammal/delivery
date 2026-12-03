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
  assert.equal(parsePricePiasters('abc'), null);
  assert.equal(parsePricePiasters('4.555'), null);
  assert.equal(parsePricePiasters('-5'), null);
  assert.equal(parsePricePiasters(''), null);
});

const header = 'name_ar,name_en,category,price,in_stock,photo\n';

test('preview: a good sheet gives items in piasters with stock and photo ref', () => {
  const preview = previewImport(
    parseDelimited(`${header}شاورما,Shawarma,Sandwiches,45,yes,shawarma.jpg\n,Fries,Sides,35,no,`),
  );
  assert.equal(preview.headerOk, true);
  assert.equal(preview.validCount, 2);
  assert.equal(preview.errorCount, 0);
  assert.deepEqual(preview.rows[0]?.item, {
    line: 2,
    nameAr: 'شاورما',
    nameEn: 'Shawarma',
    category: 'Sandwiches',
    pricePiasters: 4500,
    available: true,
    photoRef: 'shawarma.jpg',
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
  assert.equal(preview.validCount, 1);
  assert.equal(preview.errorCount, 0);
  assert.equal(templateCsv().startsWith('\uFEFF'), true);
});
