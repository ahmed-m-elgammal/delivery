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
    'a price that disagrees with the ingredient line flags the item, it does not replace it',
    () => {
      const rows = [
        ['', 'وحيه لاهمو', '', '160'],
        ['', 'صدور الدجاج الحار مشوي - ارز بطاطس - سوس', '', '200'],
      ];
      const [item] = items(rows);
      assert.equal(item.price_text, '160');
      assert.equal((item.confidence as Record<string, number>).price, 0.3);
    },
  ],
  [
    'a price that repeats the item\'s own price leaves it unflagged',
    () => {
      const rows = [
        ['', 'وحيه زنجر', '', '160'],
        ['', '4 قطع زنجر ارز - بطاطس - سوس', '', '160'],
      ];
      const [item] = items(rows);
      assert.equal(item.price_text, '160');
      assert.equal((item.confidence as Record<string, number>).price, 0.95);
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
