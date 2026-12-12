// The choices form's rules: what a proposal carries, and every reason it is
// refused before the vendor's door (0171) would queue it for an admin.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parsePricePiasters } from '../src/features/menu-import/domain/importRows.ts';
import type { ItemOptionGroup } from '../src/features/menu/domain/itemOptions.ts';
import {
  newOptionDraft,
  optionDrafts,
  optionGroupsPayload,
  optionProblems,
  optionsEdit,
  type OptionDraft,
  type OptionGroupDraft,
} from '../src/features/menu-board/domain/optionDrafts.ts';

function option(over: Partial<OptionDraft> = {}): OptionDraft {
  return { ...newOptionDraft(), nameAr: 'جبنة', nameEn: 'Cheese', price: '5', ...over };
}

function group(over: Partial<OptionGroupDraft> = {}): OptionGroupDraft {
  return {
    key: 'g1',
    nameAr: 'إضافات',
    nameEn: 'Add-ons',
    kind: 'extra',
    minSelect: '0',
    maxSelect: '2',
    options: [option(), option({ nameAr: 'طحينة', nameEn: 'Tahini', price: '3' })],
    ...over,
  };
}

const codes = (groups: OptionGroupDraft[]) =>
  optionProblems(groups, parsePricePiasters).map((problem) => problem.code);

test('a filled group becomes the jsonb 0168 reads, prices in piasters', () => {
  assert.deepEqual(optionGroupsPayload([group()], parsePricePiasters), [
    {
      name: { ar: 'إضافات', en: 'Add-ons' },
      kind: 'extra',
      min_select: 0,
      max_select: 2,
      options: [
        { name: { ar: 'جبنة', en: 'Cheese' }, price: 500, is_available: true },
        { name: { ar: 'طحينة', en: 'Tahini' }, price: 300, is_available: true },
      ],
    },
  ]);
});

test('a one-answer group is one answer whatever the form says', () => {
  const payload = optionGroupsPayload([group({ kind: 'choice', minSelect: '1', maxSelect: '9' })], parsePricePiasters);
  assert.equal(payload[0]?.max_select, 1);
});

test('a name left empty in one language is dropped, not sent as empty text', () => {
  const payload = optionGroupsPayload([group({ nameEn: '  ' })], parsePricePiasters);
  assert.deepEqual(payload[0]?.name, { ar: 'إضافات' });
});

test('a group with no options is refused', () => {
  assert.deepEqual(codes([group({ options: [] })]), ['noOptions']);
});

test('a maximum below the minimum is refused', () => {
  assert.ok(codes([group({ minSelect: '2', maxSelect: '1' })]).includes('minAboveMax'));
});

test('a one-answer group cannot ask for more than one', () => {
  assert.deepEqual(codes([group({ kind: 'choice', minSelect: '2' })]), ['minAboveOne']);
});

test('a bound above the number of options is refused', () => {
  assert.ok(codes([group({ minSelect: '0', maxSelect: '3' })]).includes('boundsAboveCount'));
});

test('two options with the same name are refused, folded the way search folds them', () => {
  const twice = group({ options: [option(), option({ nameAr: 'جبنه', nameEn: 'Other', price: '1' })] });
  assert.deepEqual(codes([twice]), ['duplicateName']);
});

test('a group and an option each need a name in one of the languages', () => {
  const nameless = group({ nameAr: '', nameEn: '', maxSelect: '1', options: [option({ nameAr: ' ', nameEn: '' })] });
  assert.deepEqual(codes([nameless]), ['groupNameMissing', 'optionNameMissing']);
});

test('a negative add-on and a price that is not a number are told apart', () => {
  const two = group({
    options: [option({ price: '-5' }), option({ nameAr: 'بصل', nameEn: 'Onion', price: 'x' })],
  });
  assert.deepEqual(codes([two]), ['priceNegative', 'priceBad']);
});

test('a price of zero is a free choice, not a mistake', () => {
  assert.deepEqual(codes([group({ maxSelect: '1', options: [option({ price: '0' })] })]), []);
});

test('a minimum that is not a whole number is refused', () => {
  assert.deepEqual(codes([group({ minSelect: '1.5' })]), ['minBad']);
});

test('Arabic digits in a bound are read the way they are in a price', () => {
  assert.deepEqual(codes([group({ minSelect: '١', maxSelect: '٢' })]), []);
});

test('a required group with every option switched off is refused, or the item cannot be sold', () => {
  const off = group({
    kind: 'choice',
    minSelect: '1',
    options: [
      option({ available: false }),
      option({ nameAr: 'طحينة', nameEn: 'Tahini', price: '3', available: false }),
    ],
  });
  assert.deepEqual(codes([off]), ['minAboveAvailable']);
});

test('a form that still says what the item says sends nothing', () => {
  const live: ItemOptionGroup[] = [
    {
      nameAr: 'إضافات',
      nameEn: 'Add-ons',
      kind: 'extra',
      minSelect: 0,
      maxSelect: 2,
      options: [
        { nameAr: 'جبنة', nameEn: 'Cheese', pricePiasters: 500, available: true },
        { nameAr: 'طحينة', nameEn: 'Tahini', pricePiasters: 300, available: true },
      ],
    },
  ];
  const result = optionsEdit(optionDrafts(live), live, parsePricePiasters);
  assert.equal(result.changed, false);
  assert.equal(result.groups, null);
  assert.deepEqual(result.problems, []);
});

test('switching one option off changes the proposal without deleting it', () => {
  const live: ItemOptionGroup[] = [
    {
      nameAr: 'إضافات',
      nameEn: 'Add-ons',
      kind: 'extra',
      minSelect: 0,
      maxSelect: 2,
      options: [
        { nameAr: 'جبنة', nameEn: 'Cheese', pricePiasters: 500, available: true },
        { nameAr: 'طحينة', nameEn: 'Tahini', pricePiasters: 300, available: true },
      ],
    },
  ];
  const drafts = optionDrafts(live);
  const first = drafts[0]?.options[0];
  assert.ok(first);
  first.available = false;
  const result = optionsEdit(drafts, live, parsePricePiasters);
  const sent = result.groups?.[0]?.options as Array<Record<string, unknown>>;
  assert.equal(sent.length, 2);
  assert.equal(sent[0]?.is_available, false);
});

test('the order the vendor put the options in is the order that is sent', () => {
  const live: ItemOptionGroup[] = [
    {
      nameAr: 'إضافات',
      nameEn: 'Add-ons',
      kind: 'extra',
      minSelect: 0,
      maxSelect: null,
      options: [
        { nameAr: 'جبنة', nameEn: 'Cheese', pricePiasters: 500, available: true },
        { nameAr: 'طحينة', nameEn: 'Tahini', pricePiasters: 300, available: true },
      ],
    },
  ];
  const drafts = optionDrafts(live);
  const group0 = drafts[0];
  assert.ok(group0);
  group0.options.reverse();
  const result = optionsEdit(drafts, live, parsePricePiasters);
  const sent = result.groups?.[0]?.options as Array<{ name: { en: string } }>;
  assert.deepEqual(
    sent.map((entry) => entry.name.en),
    ['Tahini', 'Cheese'],
  );
});

test('clearing every group is a proposal too, not an empty form', () => {
  const live: ItemOptionGroup[] = [
    {
      nameAr: 'إضافات',
      nameEn: 'Add-ons',
      kind: 'extra',
      minSelect: 0,
      maxSelect: null,
      options: [{ nameAr: 'جبنة', nameEn: 'Cheese', pricePiasters: 500, available: true }],
    },
  ];
  const result = optionsEdit([], live, parsePricePiasters);
  assert.deepEqual(result.groups, []);
  assert.equal(result.changed, true);
});
