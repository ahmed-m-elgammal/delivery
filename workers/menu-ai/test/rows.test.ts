// Which printed lines are items and which are ingredient lists is a decision,
// and it used to live in the prompt: on the two real OPA photos the model wrote
// 23 ingredient lines as rows out of 65, and a stronger prompt rule changed
// which ones, not how many. It lives here now, so it is tested here: no model,
// no network, no Cloudflare account.
//
// The cases are the real printed names from web/tests/fixtures/menus/
// opa-truth.json, plus the ingredient lines those same photos produced.

import assert from 'node:assert/strict';
import { rowsToItems } from '../src/rows.ts';

const items = (rows: string[][]): Record<string, unknown>[] => rowsToItems({ rows });
const names = (rows: string[][]): string[] =>
  items(rows).map((item) => String(item.name_ar ?? item.name_en ?? ''));
const priceOf = (rows: string[][], name: string): unknown =>
  items(rows).find((item) => (item.name_ar ?? item.name_en) === name)?.price_text ?? 'absent';

const cases: Array<[string, () => void]> = [
  [
    'an unpriced dash-joined ingredient line becomes the description of the item above',
    () => {
      const rows = [
        ['', 'بوكس اوبا', '', '580'],
        ['', 'بجره احم 150جرام - 2برجر دجاج 150جرام - البطاطس - لتر بيبي', '', ''],
      ];
      assert.deepEqual(names(rows), ['بوكس اوبا']);
      const [box] = items(rows);
      assert.equal(box.description_ar, 'بجره احم 150جرام - 2برجر دجاج 150جرام - البطاطس - لتر بيبي');
      assert.equal(box.price_text, '580');
    },
  ],
  [
    'a run of ingredient lines all lands on the nearest real item',
    () => {
      const rows = [
        ['', 'وجبه زنجر', '', '160'],
        ['', 'صوص - بطاطس - جبن', '', ''],
        ['', 'خس - طماطم - مخلل', '', ''],
      ];
      assert.deepEqual(names(rows), ['وجبه زنجر']);
      assert.equal(items(rows)[0].description_ar, 'صوص - بطاطس - جبن');
    },
  ],
  [
    'a priced dash-joined line is still folded, and its price is discarded',
    () => {
      // Page 1 prints each meal's price once and the model puts it on either the
      // name row or the ingredient line: 21 of the 23 ingredient lines on the
      // two pages carried a price. The item keeps its own.
      const rows = [
        ['', 'وحيه لاهمو', '', '160'],
        ['', 'صدور الدجاج الحار مشوي - ارز بطاطس - سوس', '', '200'],
      ];
      assert.deepEqual(names(rows), ['وحيه لاهمو']);
      assert.equal(priceOf(rows, 'وحيه لاهمو'), '160');
    },
  ],
  [
    'an ingredient line price that agrees with the item changes nothing',
    () => {
      const rows = [
        ['', 'وحيه لاهمو', '', '160'],
        ['', 'صدور الدجاج الحار مشوي - ارز بطاطس - سوس', '', '160'],
      ];
      const [item] = items(rows);
      assert.equal(item.price_text, '160');
      assert.equal((item.confidence as Record<string, number>).price, 0.95);
      assert.equal(item.review_reason, undefined);
    },
  ],
  [
    'an ingredient line price that disagrees is thrown away but tags the item above, with a reason',
    () => {
      // The flag was dropped once as noise (five firings on the two real pages,
      // each item "had its own price right"). It is back: that count was made
      // by matching names, and وجبه اوبا, printed 200, was read at 160 with the
      // 200 on its ingredient line. It matched nothing, so it was never counted.
      const rows = [
        ['', 'وحيه لاهمو', '', '160'],
        ['', 'صدور الدجاج الحار مشوي - ارز بطاطس - سوس', '', '200'],
      ];
      const [item] = items(rows);
      assert.equal(item.price_text, '160');
      assert.ok((item.confidence as Record<string, number>).price <= 0.3);
      assert.match(String(item.review_reason), /200/);
    },
  ],
  [
    'the cost: a dish printed only as a dash-joined name with a price is folded, and lost',
    () => {
      // On page 1 the model writes وجبه اوبا twice: a plain row at 160 and this
      // ingredient-shaped row at 200. The fold keeps the plain row and folds
      // this one, so nothing is lost there. If a page ever printed a dish only
      // in this shape, this is what happens: the row joins the item above it and
      // the price goes with it. The rule cannot tell the two apart from the text
      // alone, so the case is written down here instead of being a surprise.
      const rows = [
        ['', 'وحيه بانيه', '', '160'],
        ['', 'صدور الدجاج الحار مشوي - ارز بطاطس - سوس', '', '200'],
      ];
      assert.deepEqual(names(rows), ['وحيه بانيه']);
      assert.equal(priceOf(rows, 'وحيه بانيه'), '160');
    },
  ],
  [
    'a two-part name with one hyphen stays an item',
    () => {
      const rows = [['', 'شاورما - ساندوتش', '', '70']];
      assert.deepEqual(names(rows), ['شاورما - ساندوتش']);
    },
  ],
  [
    'a price range is not an ingredient list',
    () => {
      const rows = [
        ['', 'كلاسيك', '', ''],
        ['', '٢٠٠-٣٠٠-٤٠٠', '', ''],
      ];
      assert.deepEqual(names(rows), ['كلاسيك', '٢٠٠-٣٠٠-٤٠٠']);
    },
  ],
  [
    'plain dish names from the real pages are untouched',
    () => {
      const rows = [
        ['', 'بطاطس شيدر هاليبينو', '', '60'],
        ['', 'اوبا تشيز بوم', '', '280'],
        ['', 'كوردن بلو', '', '135'],
        ['', 'مكرونه فوتوتشيني', '', '170'],
      ];
      assert.deepEqual(names(rows), ['بطاطس شيدر هاليبينو', 'اوبا تشيز بوم', 'كوردن بلو', 'مكرونه فوتوتشيني']);
    },
  ],
  [
    'an ingredient line with no item above it is kept, flagged for a human',
    () => {
      const rows = [['', 'صوص - بطاطس - جبن', '', '']];
      const [only] = items(rows);
      assert.equal(only.name_ar, 'صوص - بطاطس - جبن');
      assert.equal(only.price_text, null);
      assert.equal((only.confidence as Record<string, number>).name, 0.3);
    },
  ],
  [
    'a heading is not an item, so an ingredient line under it is kept flagged',
    () => {
      const rows = [
        ['##', 'برجر', ''],
        ['', 'صوص - بطاطس - جبن', '', ''],
        ['', 'كلاسيك', '', '270'],
      ];
      assert.deepEqual(names(rows), ['صوص - بطاطس - جبن', 'كلاسيك']);
      const [line, dish] = items(rows);
      assert.equal((line.confidence as Record<string, number>).name, 0.3);
      assert.equal(dish.description_ar, undefined);
      assert.equal(dish.price_text, '270');
    },
  ],
  [
    'page 1 meals as the model read them: only the 170 above the empty row is tagged, nothing is emptied',
    () => {
      // Printed: زنجر 160, لهاليبو 160, اوبا 200, بانيه 160, فاهيتا 160, فوتوتشيني 170.
      // Read:    160, 160, 160, 160, 170, and nothing on the last row.
      const rows = [
        ['##', 'وجبات', ''],
        ['', 'وحيه زنجر', '', '160'],
        ['', 'وحيه لاهمو', '', '160'],
        ['', 'وحيه اوبا', '', '160'],
        ['', 'وحيه بانيه', '', '160'],
        ['', 'وحيه فاهيتا', '', '170'],
        ['', 'مكرونه فوتوتشيني', '', ''],
      ];
      const meals = items(rows);
      const flagged = meals.filter((item) => (item.confidence as Record<string, number>).price <= 0.3).map((item) => item.name_ar);
      // the empty row has price confidence 0 as well; it is flagged by having no price
      assert.deepEqual(flagged, ['وحيه فاهيتا', 'مكرونه فوتوتشيني']);
      const fahita = meals.find((item) => item.name_ar === 'وحيه فاهيتا') as Record<string, unknown>;
      assert.equal(fahita.price_text, '170', 'the value is kept, not blanked');
      assert.match(String(fahita.review_reason), /170.*row below/);
    },
  ],
  [
    'a correct price above a row the model dropped is tagged, not blanked (the kids meal on page 1)',
    () => {
      const rows = [
        ['##', 'وجبات الاطفال', ''],
        ['', 'وحيه كيدز ميل لحم', '', '100'],
        ['', 'وحيه كيدز ميل شكن', '', ''],
      ];
      const [meat] = items(rows);
      assert.equal(meat.price_text, '100');
      assert.ok((meat.confidence as Record<string, number>).price <= 0.3);
    },
  ],
  [
    'a priced row above an empty row in another section is left alone',
    () => {
      const rows = [
        ['##', 'بطاطس', ''],
        ['', 'بطاطس ملح', '', '35'],
        ['##', 'اضافات', ''],
        ['', 'بوله', '', ''],
      ];
      assert.equal((items(rows)[0].confidence as Record<string, number>).price, 0.95);
    },
  ],
  [
    'a section where every row has a price is left alone',
    () => {
      const rows = [
        ['##', 'بطاطس', ''],
        ['', 'بطاطس ملح', '', '35'],
        ['', 'بطاطس شيدر', '', '50'],
      ];
      for (const item of items(rows)) assert.equal((item.confidence as Record<string, number>).price, 0.95);
    },
  ],
  [
    'a printed dash is a blank the menu prints, not a missing price',
    () => {
      const rows = [
        ['##', 'سندوتشات', ''],
        ['', 'كبده', '', '60'],
        ['', 'سجق', '', '-'],
        ['', 'ميكسيكانو', '', '95'],
      ];
      const meals = items(rows);
      assert.equal(priceOf(rows, 'كبده'), '60');
      assert.equal((meals[0].confidence as Record<string, number>).price, 0.95);
    },
  ],
  [
    'rows with sizes are not touched by the section check',
    () => {
      const rows = [
        ['##', 'برجر', ''],
        ['~', '270', '210'],
        ['', 'كلاسيك', '', '270', '210'],
        ['', 'اوبش', '', ''],
      ];
      const [classic] = items(rows);
      assert.ok(Array.isArray(classic.sizes));
      assert.equal((classic.confidence as Record<string, number>).price, 0.9);
    },
  ],
  [
    'a price that is the wrong one but sits in a complete section is not seen (known gap)',
    () => {
      // Add-ons printed 25, 25, 20, 20 and read 25, 20, 20, 20: the section has
      // a price on every row, so no structural test can see it. The OPA gate in
      // photo-report.mjs is what catches this one, against the printed prices.
      const rows = [
        ['##', 'الاضافات', ''],
        ['', 'موزريلا ستيك', '', '25'],
        ['', 'بوله شيدر', '', '20'],
        ['', 'بوله هالبينو', '', '20'],
        ['', 'بوله خيار مخلل', '', '20'],
      ];
      assert.equal(priceOf(rows, 'بوله شيدر'), '20');
      assert.equal((items(rows)[1].confidence as Record<string, number>).price, 0.95);
    },
  ],
];

let failed = 0;
for (const [name, check] of cases) {
  try {
    check();
    console.log(`ok   ${name}`);
  } catch (error) {
    failed += 1;
    console.error(`FAIL ${name}`);
    console.error(error instanceof Error ? error.message : error);
  }
}

if (failed > 0) {
  console.error(`${failed} of ${cases.length} row cases failed`);
  process.exit(1);
}
console.log(`${cases.length} row cases passed`);
