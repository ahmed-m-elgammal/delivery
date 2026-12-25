'use client';

import { useCallback, useMemo, useState } from 'react';
import { menuImportRepository } from '@/features/menu-import/data';
import {
  ImportWriteError,
  type ImportWriteFailure,
} from '@/features/menu-import/data/menu-import-repository';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import { foldMenuText, type MenuCategory } from '@/features/menu/domain/menu';
import { MenuError, menuRepository } from '@/features/menu/data';
import { columnByKey, columnExists, planGrid, type MenuGrid } from '../domain/grid';
import { withDraftColumn, type DraftColumn, type DraftProblem } from '../domain/draftColumns';
import {
  checkNewItem,
  emptyNewItem,
  sectionName,
  type NewItemForm,
  type NewItemProblem,
} from '../domain/newItem';
import { useItemLibrary, type ItemLibraryState } from '@/features/item-library/presentation/useItemLibrary';
import { useBoardData, type BoardStatus } from './useBoardData';
import { useBoardEditing, type BoardEditing } from './useBoardEditing';

/** What the last add came to, said back to the vendor. Names stay unlocalized so the screen reads them in its language. */
export type AddNotice =
  | { kind: 'itemQueued'; nameAr: string; nameEn: string; columnAr: string; columnEn: string; alreadyThere: number }
  | { kind: 'columnAdded'; nameAr: string; nameEn: string }
  | { kind: 'renamed'; nameAr: string; nameEn: string }
  | { kind: 'failed'; code: ImportWriteFailure };

/** The catalog rename form, and the proposal it would queue (0320). */
export interface RenameState {
  open: boolean;
  columnKey: string | null;
}

export type RenameProblem =
  | 'nameMissing'
  | 'alreadyPending'
  | 'nameTaken'
  | 'notAllowed'
  | 'gone'
  | 'invalid'
  | 'failed';

export interface AddItemState {
  open: boolean;
  /** The column the form is pointed at, so a click on a column's own button needs no second choice. */
  columnKey: string | null;
}

export interface MenuBoardState extends BoardEditing {
  status: BoardStatus;
  grid: MenuGrid;
  categories: MenuCategory[];
  query: string;
  /** The column opened on its own, by key, or null while the whole grid is shown. */
  focused: string | null;
  addItem: AddItemState;
  newItem: NewItemForm;
  newItemProblem: NewItemProblem | null;
  addBusy: boolean;
  addColumnOpen: boolean;
  newColumn: { nameAr: string; nameEn: string };
  newColumnProblem: DraftProblem | null;
  rename: RenameState;
  renameForm: { nameAr: string; nameEn: string };
  renameProblem: RenameProblem | null;
  renameBusy: boolean;
  addNotice: AddNotice | null;
  /** The item library, opened from this board: adding a product that already exists. */
  library: ItemLibraryState;
  setQuery: (value: string) => void;
  reload: () => void;
  focusColumn: (key: string) => void;
  showGrid: () => void;
  openAddItem: (columnKey: string | null) => void;
  closeAddItem: () => void;
  editNewItem: (change: (form: NewItemForm) => NewItemForm) => void;
  chooseItemColumn: (columnKey: string) => void;
  submitNewItem: () => void;
  openAddColumn: () => void;
  closeAddColumn: () => void;
  editNewColumn: (change: (form: { nameAr: string; nameEn: string }) => { nameAr: string; nameEn: string }) => void;
  submitNewColumn: () => void;
  openRename: (columnKey: string) => void;
  closeRename: () => void;
  editRename: (change: (form: { nameAr: string; nameEn: string }) => { nameAr: string; nameEn: string }) => void;
  submitRename: () => void;
  dismissAddNotice: () => void;
  showMore: (columnKey: string) => void;
}

const NO_COLUMN = { nameAr: '', nameEn: '' };

/**
 * The grid's state: the reads, the editing the board already did, and the two
 * things this screen adds - a column opened on its own, and the add-item and
 * add-column forms. Both adds queue for admin approval; neither writes a live
 * row, and a column that has no catalog yet lives in this browser until the
 * first item queued in it is approved.
 */
export function useMenuBoard(vendorId: string | null): MenuBoardState {
  const data = useBoardData(vendorId);
  const [query, setQuery] = useState('');
  const [focused, setFocused] = useState<string | null>(null);
  const [addItem, setAddItem] = useState<AddItemState>({ open: false, columnKey: null });
  const [newItem, setNewItem] = useState<NewItemForm>(emptyNewItem);
  const [newItemProblem, setNewItemProblem] = useState<NewItemProblem | null>(null);
  const [addBusy, setAddBusy] = useState(false);
  const [addColumnOpen, setAddColumnOpen] = useState(false);
  const [newColumn, setNewColumn] = useState(NO_COLUMN);
  const [newColumnProblem, setNewColumnProblem] = useState<DraftProblem | null>(null);
  const [rename, setRename] = useState<RenameState>({ open: false, columnKey: null });
  const [renameForm, setRenameForm] = useState(NO_COLUMN);
  const [renameProblem, setRenameProblem] = useState<RenameProblem | null>(null);
  const [renameBusy, setRenameBusy] = useState(false);
  const [addNotice, setAddNotice] = useState<AddNotice | null>(null);
  const library = useItemLibrary(vendorId);

  const editing = useBoardEditing({
    vendorId,
    categories: data.categories,
    items: data.items,
    reload: data.reload,
    blocked: query.trim() !== '',
  });

  const grid = useMemo(() => {
    // folded the way the database folds it, so a bare alef finds أ
    const word = foldMenuText(query);
    const shown =
      word === ''
        ? data.items
        : data.items.filter(
            (item) => foldMenuText(item.nameAr).includes(word) || foldMenuText(item.nameEn).includes(word),
          );
    return planGrid({
      categories: data.categories,
      items: shown,
      pending: data.pending,
      drafts: data.drafts,
      more: data.more,
    });
  }, [data.categories, data.items, data.pending, data.drafts, data.more, query]);

  const focusColumn = useCallback((key: string) => {
    setFocused(key);
    setAddNotice(null);
  }, []);

  const showGrid = useCallback(() => setFocused(null), []);

  const openAddItem = useCallback(
    (columnKey: string | null) => {
      setNewItem(emptyNewItem);
      setNewItemProblem(null);
      setAddNotice(null);
      setAddItem({ open: true, columnKey: columnKey ?? grid.columns[0]?.key ?? null });
    },
    [grid.columns],
  );

  const closeAddItem = useCallback(() => setAddItem({ open: false, columnKey: null }), []);

  const editNewItem = useCallback((change: (form: NewItemForm) => NewItemForm) => {
    setNewItem((current) => change(current));
    setNewItemProblem(null);
  }, []);

  const chooseItemColumn = useCallback((columnKey: string) => {
    setAddItem((current) => ({ ...current, columnKey }));
  }, []);

  const submitNewItem = useCallback(() => {
    if (!vendorId || addBusy) return;
    const column = columnByKey(grid, addItem.columnKey);
    if (!column) return;
    const check = checkNewItem(newItem, sectionName(column.nameAr, column.nameEn), parsePricePiasters);
    if (!check.ok) {
      setNewItemProblem(check.problem);
      return;
    }
    setAddBusy(true);
    menuImportRepository
      .submit([check.product])
      .then((result) => {
        setAddNotice({
          kind: 'itemQueued',
          nameAr: newItem.nameAr,
          nameEn: newItem.nameEn,
          columnAr: column.nameAr,
          columnEn: column.nameEn,
          alreadyThere: result.alreadyThere,
        });
        setAddItem({ open: false, columnKey: null });
        setNewItem(emptyNewItem);
        data.reload();
      })
      .catch((error) => {
        setAddNotice({ kind: 'failed', code: error instanceof ImportWriteError ? error.code : 'failed' });
      })
      .finally(() => setAddBusy(false));
  }, [addBusy, addItem.columnKey, data, grid, newItem, vendorId]);

  const openAddColumn = useCallback(() => {
    setNewColumn(NO_COLUMN);
    setNewColumnProblem(null);
    setAddNotice(null);
    setAddColumnOpen(true);
  }, []);

  const closeAddColumn = useCallback(() => setAddColumnOpen(false), []);

  const editNewColumn = useCallback(
    (change: (form: { nameAr: string; nameEn: string }) => { nameAr: string; nameEn: string }) => {
      setNewColumn((current) => change(current));
      setNewColumnProblem(null);
    },
    [],
  );

  const submitNewColumn = useCallback(() => {
    if (newColumn.nameAr.trim() === '' && newColumn.nameEn.trim() === '') {
      setNewColumnProblem('nameMissing');
      return;
    }
    // a live catalog or a queued column already carries this name: accepting it
    // would open a column the grid then folds away, so it is refused here
    if (columnExists(grid.columns, newColumn.nameAr, newColumn.nameEn)) {
      setNewColumnProblem('duplicate');
      return;
    }
    const result = withDraftColumn(data.drafts, newColumn.nameAr, newColumn.nameEn);
    if (result.problem !== null || result.added === null) {
      setNewColumnProblem(result.problem);
      return;
    }
    data.addDraft(result.added);
    setAddColumnOpen(false);
    setNewColumn(NO_COLUMN);
    // the new column opens on its own, so the vendor can add its first item
    setFocused(result.added.key);
    setAddNotice({ kind: 'columnAdded', nameAr: result.added.nameAr, nameEn: result.added.nameEn });
  }, [data, grid.columns, newColumn]);

  const openRename = useCallback(
    (columnKey: string) => {
      const column = columnByKey(grid, columnKey);
      if (!column || column.categoryId === null) return;
      // the form opens on the names the catalog has now, so the vendor edits a
      // name instead of retyping one
      setRenameForm({ nameAr: column.nameAr, nameEn: column.nameEn });
      setRenameProblem(null);
      setAddNotice(null);
      setRename({ open: true, columnKey });
    },
    [grid],
  );

  const closeRename = useCallback(() => setRename({ open: false, columnKey: null }), []);

  const editRename = useCallback(
    (change: (form: { nameAr: string; nameEn: string }) => { nameAr: string; nameEn: string }) => {
      setRenameForm((current) => change(current));
      setRenameProblem(null);
    },
    [],
  );

  const submitRename = useCallback(() => {
    const column = columnByKey(grid, rename.columnKey);
    if (!column || column.categoryId === null || renameBusy) return;
    if (renameForm.nameAr.trim() === '' && renameForm.nameEn.trim() === '') {
      setRenameProblem('nameMissing');
      return;
    }
    setRenameBusy(true);
    menuRepository
      .submitCategoryRename(column.categoryId, { ar: renameForm.nameAr, en: renameForm.nameEn })
      .then(() => {
        setAddNotice({ kind: 'renamed', nameAr: column.nameAr, nameEn: column.nameEn });
        setRename({ open: false, columnKey: null });
        data.reload();
      })
      .catch((error) => {
        setRenameProblem(error instanceof MenuError ? (error.code as RenameProblem) : 'failed');
      })
      .finally(() => setRenameBusy(false));
  }, [data, grid, rename.columnKey, renameBusy, renameForm]);

  const dismissAddNotice = useCallback(() => setAddNotice(null), []);

  const showMore = useCallback(
    (columnKey: string) => {
      const column = columnByKey(grid, columnKey);
      if (column?.categoryId) void data.showMore(column.categoryId);
    },
    [data, grid],
  );

  return {
    ...editing,
    status: data.status,
    grid,
    categories: data.categories,
    query,
    focused,
    addItem,
    newItem,
    newItemProblem,
    addBusy,
    addColumnOpen,
    newColumn,
    newColumnProblem,
    rename,
    renameForm,
    renameProblem,
    renameBusy,
    addNotice,
    library,
    setQuery,
    reload: data.reload,
    focusColumn,
    showGrid,
    openAddItem,
    closeAddItem,
    editNewItem,
    chooseItemColumn,
    submitNewItem,
    openAddColumn,
    closeAddColumn,
    editNewColumn,
    submitNewColumn,
    openRename,
    closeRename,
    editRename,
    submitRename,
    dismissAddNotice,
    showMore,
  };
}

export type { DraftColumn };
