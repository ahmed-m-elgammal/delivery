// The choices section inside the item editor, rendered from the real component
// and the real dictionaries: the fields a vendor sees, and the sentence they
// read when a field is wrong, in both languages.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { MenuItem } from '../src/features/menu/domain/menu.ts';
import type { OptionGroupDraft } from '../src/features/menu-board/domain/optionDrafts.ts';
import type { ItemOptionsState } from '../src/features/menu-board/presentation/useItemOptions.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { OptionGroupEditor } = await import(
  '../src/features/menu-board/presentation/components/OptionGroupEditor.tsx'
);
const { OptionsSection } = await import(
  '../src/features/menu-board/presentation/components/OptionsSection.tsx'
);

const group: OptionGroupDraft = {
  key: 'g1',
  nameAr: 'إضافات',
  nameEn: 'Add-ons',
  kind: 'extra',
  minSelect: '0',
  maxSelect: '2',
  options: [
    { key: 'o1', nameAr: 'جبنة', nameEn: 'Cheese', price: '5', available: true },
    { key: 'o2', nameAr: 'طحينة', nameEn: 'Tahini', price: '3', available: false },
  ],
};

function state(over: Partial<ItemOptionsState> = {}): ItemOptionsState {
  const noop = () => undefined;
  return {
    status: 'ready',
    live: [],
    groups: [group],
    problems: [],
    outcome: null,
    busy: false,
    dirty: false,
    rejected: false,
    retry: noop,
    addGroup: noop,
    removeGroup: noop,
    changeGroup: noop,
    reorderGroup: noop,
    addOption: noop,
    removeOption: noop,
    changeOption: noop,
    reorderOption: noop,
    submit: noop,
    ...over,
  };
}

const item = (pendingEdit = false): MenuItem => ({
  id: 'kebab',
  categoryId: 'grills',
  nameAr: 'كباب',
  nameEn: 'Kebab',
  available: true,
  needsPreparation: true,
  pendingEdit,
  pendingCategoryId: null,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  variants: [{ id: 'v1', labelAr: '', labelEn: '', pricePiasters: 14000 }],
});

test('the group editor shows both names, both kinds, the bounds and the options', () => {
  const english = renderScreen(
    createElement(OptionGroupEditor, { group, state: state(), locked: false }),
    'en',
  );
  assert.match(english, /Group name in Arabic/);
  assert.match(english, /Group name in English/);
  assert.match(english, /One answer/);
  assert.match(english, /Any number/);
  assert.match(english, /Least the customer picks/);
  assert.match(english, /Most the customer picks/);
  assert.match(english, /Add-on in EGP/);
  assert.match(english, /Add an option/);
  assert.match(english, /Remove group/);

  const arabic = renderScreen(
    createElement(OptionGroupEditor, { group, state: state(), locked: false }),
    'ar',
  );
  assert.match(arabic, /اسم المجموعة بالعربي/);
  assert.match(arabic, /إجابة واحدة/);
  assert.match(arabic, /أقل عدد يختاره العميل/);
  assert.match(arabic, /إضافة اختيار/);
  assert.match(arabic, /حذف المجموعة/);
});

test('a one-answer group does not ask for a maximum, because it is one answer', () => {
  const one = { ...group, kind: 'choice' as const, maxSelect: '' };
  const english = renderScreen(createElement(OptionGroupEditor, { group: one, state: state(), locked: false }), 'en');
  assert.doesNotMatch(english, /Most the customer picks/);
});

test('a switched-off option is shown as off without being deleted', () => {
  const english = renderScreen(
    createElement(OptionGroupEditor, { group, state: state(), locked: false }),
    'en',
  );
  // one option on, one off: the switch says which, and neither is deleted
  assert.match(english, /Available/);
  assert.match(english, /Switched off/);
});

test('every refusal is a sentence the vendor can act on, in both languages', () => {
  const problems: ItemOptionsState['problems'] = [
    { code: 'groupNameMissing', groupKey: 'g1' },
    { code: 'noOptions', groupKey: 'g1' },
    { code: 'priceNegative', groupKey: 'g1', optionKey: 'o1' },
  ];
  const english = renderScreen(
    createElement(OptionGroupEditor, { group, state: state({ problems }), locked: false }),
    'en',
  );
  assert.match(english, /Add the group name in Arabic or English\./);
  assert.match(english, /A group needs at least one option\./);
  assert.match(english, /An add-on cannot be below zero\./);

  const arabic = renderScreen(
    createElement(OptionGroupEditor, { group, state: state({ problems }), locked: false }),
    'ar',
  );
  assert.match(arabic, /أضف اسم المجموعة بالعربي أو الإنجليزي\./);
  assert.match(arabic, /المجموعة تحتاج اختيارًا واحدًا على الأقل\./);
  assert.match(arabic, /الإضافة لا تكون أقل من صفر\./);
});

test('the section sits in the item editor and names itself in both languages', () => {
  const english = renderScreen(
    createElement(OptionsSection, {
      item: item(),
      pending: false,
      onQueued: () => undefined,
      onDirtyChange: () => undefined,
    }),
    'en',
  );
  assert.match(english, /Choices/);
  assert.match(english, /An admin approves them before customers see them\./);

  const arabic = renderScreen(
    createElement(OptionsSection, {
      item: item(),
      pending: false,
      onQueued: () => undefined,
      onDirtyChange: () => undefined,
    }),
    'ar',
  );
  assert.match(arabic, /الاختيارات/);
  assert.match(arabic, /تظهر للعملاء بعد موافقة الإدارة/);
});

test('an item with a change already waiting says so instead of offering the editor', () => {
  const english = renderScreen(
    createElement(OptionsSection, {
      item: item(true),
      pending: true,
      onQueued: () => undefined,
      onDirtyChange: () => undefined,
    }),
    'en',
  );
  // the sheet says it once; the section only stops offering the editor
  assert.doesNotMatch(english, /Edit choices/);
  assert.doesNotMatch(english, /already waiting for approval/);
});
