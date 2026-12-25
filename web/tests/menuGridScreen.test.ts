// The grid as a reader sees it: which columns, which rows, the two add buttons,
// one column opened on its own, and the forms behind the buttons. Rendered with
// the real component and the real dictionaries, one language at a time.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { MenuCategory, MenuItem } from '../src/features/menu/domain/menu.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { MenuGridView } = await import(
  '../src/features/menu-board/presentation/components/MenuGridView.tsx'
);
const { GridAddColumn, GridAddItem } = await import(
  '../src/features/menu-board/presentation/components/GridAddSheets.tsx'
);
const { BoardNotices } = await import(
  '../src/features/menu-board/presentation/components/BoardNotices.tsx'
);
const { GridRenameColumn } = await import(
  '../src/features/menu-board/presentation/components/GridRenameColumn.tsx'
);
const { planGrid } = await import('../src/features/menu-board/domain/grid.ts');
type State = import('../src/features/menu-board/presentation/useMenuBoard.ts').MenuBoardState;

const categories: MenuCategory[] = [
  { id: 'c-sandwiches', nameAr: 'سندوتشات', nameEn: 'Sandwiches' },
  { id: 'c-drinks', nameAr: 'مشروبات', nameEn: 'Drinks' },
];

const item = (id: string, categoryId: string | null, nameAr: string, nameEn: string): MenuItem => ({
  id,
  categoryId,
  nameAr,
  nameEn,
  available: true,
  needsPreparation: true,
  pendingEdit: false,
  pendingCategoryId: null,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  variants: [{ id: `${id}-v`, labelAr: '', labelEn: '', pricePiasters: 4500 }],
});

const items = [
  item('i1', 'c-sandwiches', 'شاورما فراخ', 'Chicken shawarma'),
  item('i2', 'c-drinks', 'بيبسي', 'Pepsi'),
];

const noop = () => undefined;

// the library sheet is shut on this screen: it opens from its own button, and
// its own test drives it
const library = {
  open: false,
  photoFor: null,
  available: true,
  query: '',
  sectionId: null,
  sections: [],
  products: [],
  status: 'loading' as const,
  more: false,
  loadingMore: false,
  tooShort: false,
  notAllowed: false,
  adding: null,
  price: '',
  addBusy: false,
  addProblem: null,
  queued: [],
  beginAdd: noop,
  cancelAdd: noop,
  setPrice: noop,
  submitAdd: noop,
  openForPhoto: noop,
  pickPhoto: noop,
  openLibrary: noop,
  closeLibrary: noop,
  setQuery: noop,
  chooseSection: noop,
  loadMore: noop,
  retry: noop,
};

function boardState(over: Record<string, unknown> = {}): State {
  return {
    status: 'ready',
    grid: planGrid({ categories, items, pending: [], drafts: [] }),
    categories,
    query: '',
    focused: null,
    addItem: { open: false, columnKey: null },
    newItem: { nameAr: '', nameEn: '', price: '' },
    newItemProblem: null,
    addBusy: false,
    addColumnOpen: false,
    newColumn: { nameAr: '', nameEn: '' },
    newColumnProblem: null,
    rename: { open: false, columnKey: null },
    renameForm: { nameAr: '', nameEn: '' },
    renameProblem: null,
    renameBusy: false,
    removeColumn: { open: false, columnKey: null },
    removeColumnProblem: null,
    removeItemCount: 0,
    removeColumnBusy: false,
    addNotice: null,
    library,
    drag: null,
    confirm: null,
    sheet: null,
    moveDialog: null,
    outcome: null,
    busy: false,
    priceDrafts: null,
    priceProblem: null,
    priceCount: 0,
    startPress: noop,
    pressMove: noop,
    pressEnd: noop,
    cancelDrag: noop,
    askMove: noop,
    askArchive: noop,
    confirmSend: noop,
    dismissConfirm: noop,
    openSheet: noop,
    closeSheet: noop,
    editSheet: noop,
    submitSheet: noop,
    openMoveDialog: noop,
    chooseMove: noop,
    closeMoveDialog: noop,
    dismissOutcome: noop,
    openPrices: noop,
    closePrices: noop,
    setPrice: noop,
    sendPrices: noop,
    setQuery: noop,
    reload: noop,
    focusColumn: noop,
    showGrid: noop,
    openAddItem: noop,
    closeAddItem: noop,
    editNewItem: noop,
    chooseItemColumn: noop,
    submitNewItem: noop,
    openAddColumn: noop,
    closeAddColumn: noop,
    editNewColumn: noop,
    submitNewColumn: noop,
    openRename: noop,
    closeRename: noop,
    editRename: noop,
    submitRename: noop,
    openRemoveColumn: noop,
    closeRemoveColumn: noop,
    submitRemoveColumn: noop,
    dismissAddNotice: noop,
    showMore: noop,
    ...over,
  } as State;
}

const card = {
  pendingLabel: () => null,
  onOpen: noop,
  onActions: noop,
  onPress: noop,
  onMove: noop,
  onEnd: noop,
};

/**
 * The grid, the two forms, and nothing else: the toolbar above them is the
 * screen's own frame and imports next/link, which this harness does not load.
 */
const render = (state: State, locale: 'en' | 'ar') =>
  renderScreen(
    createElement(
      'div',
      null,
      createElement(BoardNotices, { state }),
      createElement(MenuGridView, { state, card }),
      createElement(GridAddItem, { state }),
      createElement(GridAddColumn, { state }),
      createElement(GridRenameColumn, { state }),
    ),
    locale,
  );

test('the grid shows every catalog as a column, with its items under it', () => {
  const en = render(boardState(), 'en');
  assert.match(en, /Sandwiches/);
  assert.match(en, /Drinks/);
  assert.match(en, /Chicken shawarma/);
  assert.match(en, /Pepsi/);
});

test('the same grid reads in Arabic, columns and rows together', () => {
  const ar = render(boardState(), 'ar');
  assert.match(ar, /سندوتشات/);
  assert.match(ar, /مشروبات/);
  assert.match(ar, /شاورما فراخ/);
});

test('the two add buttons sit at the end of the columns', () => {
  const en = render(boardState(), 'en');
  assert.match(en, /Add item/);
  assert.match(en, /Add column/);
  const ar = render(boardState(), 'ar');
  assert.match(ar, /ضيف صنف/);
  assert.match(ar, /ضيف قسم/);
});

test('the library entry is offered only where the database has the library', () => {
  // a dashboard can be deployed ahead of its migrations (production, until the
  // library is rolled out there): the door must not be there to be tapped
  const offered = render(boardState(), 'en');
  assert.match(offered, /Add from the library/);
  const withheld = render(boardState({ library: { ...library, available: false } }), 'en');
  assert.doesNotMatch(withheld, /Add from the library/);
  // and the rest of the board is untouched by the entry's absence
  assert.match(withheld, /Add item/);
  assert.match(withheld, /Add column/);
});

test('an item queued for approval shows in its column, marked as waiting', () => {
  const state = boardState({
    grid: planGrid({
      categories,
      items,
      pending: [
        { editId: 'e1', nameAr: 'شاورما جديدة', nameEn: 'New shawarma', sectionAr: 'سندوتشات', sectionEn: 'Sandwiches', pricePiasters: 5000 },
      ],
      drafts: [],
    }),
  });
  const en = render(state, 'en');
  assert.match(en, /New shawarma/);
  assert.match(en, /waiting for approval/);
  const ar = render(state, 'ar');
  assert.match(ar, /شاورما جديدة/);
  assert.match(ar, /مستني الموافقة/);
});

test('a column with no catalog behind it says so instead of looking empty for no reason', () => {
  const state = boardState({
    grid: planGrid({
      categories,
      items,
      pending: [],
      drafts: [{ key: 'draft:حلويات', nameAr: 'حلويات', nameEn: 'Sweets' }],
    }),
  });
  const en = render(state, 'en');
  assert.match(en, /Sweets/);
  assert.match(en, /No catalog yet/);
});

test('one column opened on its own shows that column and a way back, and nothing else', () => {
  const state = boardState({ focused: 'category:c-drinks' });
  const en = render(state, 'en');
  assert.match(en, /Pepsi/);
  assert.match(en, /All catalogs/);
  assert.doesNotMatch(en, /Chicken shawarma/);
});

test('the add-item form asks for the catalog, the two names and one price', () => {
  const state = boardState({ addItem: { open: true, columnKey: 'category:c-sandwiches' } });
  const en = render(state, 'en');
  assert.match(en, /Add an item/);
  assert.match(en, /Category/);
  assert.match(en, /Name in Arabic/);
  assert.match(en, /Name in English/);
  assert.match(en, /Price/);
  assert.match(en, /Send for approval/);
  const ar = render(state, 'ar');
  assert.match(ar, /القسم/);
  assert.match(ar, /السعر/);
});

test('the add-column form asks for a name and says when the column reaches customers', () => {
  const state = boardState({ addColumnOpen: true });
  const en = render(state, 'en');
  assert.match(en, /Add a catalog/);
  assert.match(en, /A catalog reaches customers when an admin approves its first item/);
  const ar = render(state, 'ar');
  assert.match(ar, /ضيف قسم/);
});

test('a change queued from an item says so, because the sheet closes on send', () => {
  const state = boardState({
    outcome: { kind: 'queuedChange', item: items[0] },
  });
  const en = render(state, 'en');
  assert.match(en, /Sent for approval\. Chicken shawarma changes for customers after an admin approves it\./);
  const ar = render(state, 'ar');
  assert.match(ar, /اتبعت للموافقة/);
});

test('every catalog carries its own rename control, and a column with no catalog behind it does not', () => {
  const state = boardState({
    grid: planGrid({
      categories,
      items,
      pending: [],
      drafts: [{ key: 'draft:حلويات', nameAr: 'حلويات', nameEn: 'Sweets' }],
    }),
  });
  const en = render(state, 'en');
  // two live catalogs, two controls; the waiting column has nothing to rename
  assert.equal((en.match(/Rename/g) ?? []).length, 2);
  const ar = render(state, 'ar');
  assert.equal((ar.match(/غيّر الاسم/g) ?? []).length, 2);
});

test('the rename form opens on the names the catalog has now, in both languages', () => {
  const state = boardState({
    rename: { open: true, columnKey: 'category:c-sandwiches' },
    renameForm: { nameAr: 'سندوتشات', nameEn: 'Sandwiches' },
  });
  const en = render(state, 'en');
  assert.match(en, /Rename Sandwiches/);
  assert.match(en, /The new name reaches customers once an admin approves it/);
  assert.match(en, /Name in Arabic/);
  assert.match(en, /Name in English/);
  assert.match(en, /Send for approval/);
  const ar = render(state, 'ar');
  assert.match(ar, /غيّر اسم سندوتشات/);
  assert.match(ar, /الاسم الجديد بيوصل للعملاء/);
});

test('a rename already waiting is refused in words the vendor can act on', () => {
  const state = boardState({
    rename: { open: true, columnKey: 'category:c-drinks' },
    renameForm: { nameAr: 'مشروبات', nameEn: 'Drinks' },
    renameProblem: 'alreadyPending',
  });
  assert.match(render(state, 'en'), /A rename is already waiting for this catalog/);
  assert.match(render(state, 'ar'), /في تغيير اسم مستني الموافقة/);
});

test('a shop with no items at all is told how to fill the grid', () => {
  const state = boardState({ grid: planGrid({ categories: [], items: [], pending: [], drafts: [] }) });
  const en = render(state, 'en');
  assert.match(en, /No items on your menu yet/);
});
