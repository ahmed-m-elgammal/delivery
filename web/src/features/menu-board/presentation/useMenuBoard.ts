'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { MenuError, menuRepository } from '@/features/menu/data';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import type { ItemEdit, MenuCategory, MenuItem } from '@/features/menu/domain/menu';
import { layoutMenuBoard, type MenuBoardLayout } from '../domain/board';
import { draftFor, sheetEdit, type SheetDraft, type SheetProblem } from '../domain/itemSheet';
import { useBoardDrag, type DragState, type DropDecision } from './useBoardDrag';
import { useBulkPrices } from './useBulkPrices';

/** The server caps one read at 50 rows; a section that has more offers "show more". */
export const BOARD_SECTION_LIMIT = 50;
export type BoardStatus = 'loading' | 'ready' | 'error';

export type BoardOutcome =
  | { kind: 'nothing' }
  | { kind: 'queuedMove'; item: MenuItem; to: MenuCategory }
  | { kind: 'queuedChange'; item: MenuItem }
  | { kind: 'failed'; item: MenuItem; from: MenuCategory | null }
  | { kind: 'notAllowed' }
  | { kind: 'alreadyPending' }
  | { kind: 'queuedPrices'; count: number; failed: boolean };

export interface SheetState {
  item: MenuItem;
  draft: SheetDraft;
  problem: SheetProblem | null;
}

export type { DragState };
export interface MoveDialogState {
  item: MenuItem;
  choice: string | null;
}

export interface BoardConfirm {
  /** What the confirmation is about to send, so the sheet can name both ends. */
  decision: { kind: 'move'; item: MenuItem; to: MenuCategory } | { kind: 'archive'; item: MenuItem };
}

export interface MenuBoardState {
  status: BoardStatus;
  layout: MenuBoardLayout;
  categories: MenuCategory[];
  query: string;
  drag: DragState | null;
  confirm: BoardConfirm | null;
  sheet: SheetState | null;
  moveDialog: MoveDialogState | null;
  outcome: BoardOutcome | null;
  busy: boolean;
  /** Open bulk price list, or null when it is closed. */
  priceDrafts: Record<string, string> | null;
  priceProblem: 'badPrice' | 'noChange' | null;
  /** How many prices in the open list actually changed. */
  priceCount: number;
  /** Items a section has beyond the rows already read, by section id. */
  more: Record<string, number>;
  setQuery: (value: string) => void;
  reload: () => void;
  startPress: (item: MenuItem, event: React.PointerEvent) => void;
  pressMove: (event: React.PointerEvent) => void;
  pressEnd: (event: React.PointerEvent) => void;
  cancelDrag: () => void;
  askMove: (item: MenuItem, to: MenuCategory) => void;
  askArchive: (item: MenuItem) => void;
  confirmSend: () => void;
  dismissConfirm: () => void;
  openSheet: (item: MenuItem) => void;
  closeSheet: () => void;
  editSheet: (change: (draft: SheetDraft) => SheetDraft) => void;
  submitSheet: () => void;
  openMoveDialog: (item: MenuItem) => void;
  chooseMove: (categoryId: string) => void;
  closeMoveDialog: () => void;
  showMore: (categoryId: string) => void;
  dismissOutcome: () => void;
  openPrices: () => void;
  closePrices: () => void;
  setPrice: (itemId: string, text: string) => void;
  sendPrices: () => void;
}

const emptyLayout: MenuBoardLayout = { columns: [], loose: [] };

/**
 * The menu board's state: every section read on its own so a section knows how
 * many items it has, the press that becomes a drag, the confirmation, and the
 * one insert that follows it. Nothing here writes a live row: a move, a rename
 * and a removal are all pending item_edits rows that an admin approves.
 */
export function useMenuBoard(vendorId: string | null): MenuBoardState {
  const [status, setStatus] = useState<BoardStatus>('loading');
  const [categories, setCategories] = useState<MenuCategory[]>([]);
  const [items, setItems] = useState<MenuItem[]>([]);
  const [more, setMore] = useState<Record<string, number>>({});
  const [query, setQuery] = useState('');
  const [confirm, setConfirm] = useState<BoardConfirm | null>(null);
  const [sheet, setSheet] = useState<SheetState | null>(null);
  const [moveDialog, setMoveDialog] = useState<MoveDialogState | null>(null);
  const [outcome, setOutcome] = useState<BoardOutcome | null>(null);
  const [busy, setBusy] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);

  const load = useCallback(async () => {
    if (!vendorId) return;
    setStatus('loading');
    try {
      const sections = await menuRepository.categories(vendorId);
      const [all, ...perSection] = await Promise.all([
        menuRepository.page({ vendorId, categoryId: null, query: '', cursor: null, limit: BOARD_SECTION_LIMIT }),
        ...sections.map((category) =>
          menuRepository.page({
            vendorId,
            categoryId: category.id,
            query: '',
            cursor: null,
            limit: BOARD_SECTION_LIMIT,
          }),
        ),
      ]);
      const byId = new Map<string, MenuItem>();
      for (const item of [...all.items, ...perSection.flatMap((page) => page.items)]) byId.set(item.id, item);
      setCategories(sections);
      setItems([...byId.values()]);
      setMore(
        Object.fromEntries(
          sections.map((category, index) => [
            category.id,
            Math.max(0, (perSection[index]?.total ?? 0) - (perSection[index]?.items.length ?? 0)),
          ]),
        ),
      );
      setStatus('ready');
    } catch {
      setStatus('error');
    }
  }, [vendorId]);

  useEffect(() => {
    void load();
  }, [load, reloadKey]);

  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  const layout = useMemo(() => {
    const word = query.trim().toLowerCase();
    const shown =
      word === ''
        ? items
        : items.filter(
            (item) =>
              item.nameAr.toLowerCase().includes(word) || item.nameEn.toLowerCase().includes(word),
          );
    return layoutMenuBoard(categories, shown);
  }, [categories, items, query]);

  // --- the press that becomes a drag -------------------------------------
  const handleDecision = useCallback((decision: DropDecision) => {
    if (decision.kind === 'move') setConfirm({ decision: { kind: 'move', item: decision.item, to: decision.to } });
    else if (decision.kind === 'archive') setConfirm({ decision: { kind: 'archive', item: decision.item } });
    else if (decision.kind === 'alreadyPending') setOutcome({ kind: 'alreadyPending' });
    else setOutcome({ kind: 'nothing' });
  }, []);

  const { drag, startPress, pressMove, pressEnd, cancelDrag } = useBoardDrag({
    categories,
    blocked: query.trim() !== '',
    onPickUp: () => setOutcome(null),
    onTap: () => setOutcome(null),
    onDecision: handleDecision,
  });

  // --- the one insert ----------------------------------------------------
  const submit = useCallback(
    (edit: ItemEdit, item: MenuItem, to?: MenuCategory) => {
      if (!vendorId || busy) return;
      const from = categories.find((category) => category.id === item.categoryId) ?? null;
      setBusy(true);
      void (async () => {
        try {
          await menuRepository.submitItemEdit(vendorId, edit);
          setOutcome(to ? { kind: 'queuedMove', item, to } : { kind: 'queuedChange', item });
        } catch (error) {
          const code = error instanceof MenuError ? error.code : 'failed';
          setOutcome(
            code === 'alreadyPending'
              ? { kind: 'alreadyPending' }
              : code === 'notAllowed'
                ? { kind: 'notAllowed' }
                : { kind: 'failed', item, from },
          );
        }
        setBusy(false);
        await load();
      })();
    },
    [busy, categories, load, vendorId],
  );

  const askMove = useCallback((item: MenuItem, to: MenuCategory) => {
    setMoveDialog(null);
    setConfirm({ decision: { kind: 'move', item, to } });
  }, []);

  const askArchive = useCallback((item: MenuItem) => {
    setSheet(null);
    setMoveDialog(null);
    setConfirm({ decision: { kind: 'archive', item } });
  }, []);

  const confirmSend = useCallback(() => {
    const current = confirm;
    if (!current) return;
    if (current.decision.kind === 'move') {
      const { item, to } = current.decision;
      submit({ kind: 'move', itemId: item.id, categoryId: to.id }, item, to);
    } else {
      submit({ kind: 'archive', itemId: current.decision.item.id }, current.decision.item);
    }
    setConfirm(null);
  }, [confirm, submit]);

  // --- the bulk price path -----------------------------------------------
  const {
    priceDrafts,
    priceProblem,
    priceCount,
    openPrices,
    closePrices,
    setPrice,
    sendPrices,
  } = useBulkPrices({
    vendorId,
    items,
    busy,
    setBusy,
    onOpen: () => setOutcome(null),
    onDone: async (count, failed) => {
      setOutcome({ kind: 'queuedPrices', count, failed });
      await load();
    },
  });

  const openSheet = useCallback((item: MenuItem) => {
    setOutcome(null);
    setSheet({ item, draft: draftFor(item), problem: null });
  }, []);

  const closeSheet = useCallback(() => setSheet(null), []);

  const editSheet = useCallback((change: (draft: SheetDraft) => SheetDraft) => {
    setSheet((current) => (current ? { ...current, draft: change(current.draft), problem: null } : current));
  }, []);

  const submitSheet = useCallback(() => {
    const current = sheet;
    if (!current) return;
    const result = sheetEdit(current.item, current.draft, parsePricePiasters);
    if (!result.edit) {
      setSheet({ ...current, problem: result.problem });
      return;
    }
    submit(result.edit, current.item);
    setSheet(null);
  }, [sheet, submit]);

  const openMoveDialog = useCallback((item: MenuItem) => {
    setSheet(null);
    setMoveDialog({ item, choice: null });
  }, []);

  const chooseMove = useCallback((categoryId: string) => {
    setMoveDialog((current) => (current ? { ...current, choice: categoryId } : current));
  }, []);

  const closeMoveDialog = useCallback(() => setMoveDialog(null), []);

  const showMore = useCallback(
    async (categoryId: string) => {
      if (!vendorId) return;
      const section = layout.columns.find((column) => column.category.id === categoryId);
      const last = section?.items[section.items.length - 1];
      try {
        const page = await menuRepository.page({
          vendorId,
          categoryId,
          query: '',
          cursor: last ? { sort: last.sortOrder, id: last.id } : null,
          limit: BOARD_SECTION_LIMIT,
        });
        setItems((current) => {
          const byId = new Map(current.map((item) => [item.id, item]));
          for (const item of page.items) byId.set(item.id, item);
          return [...byId.values()];
        });
        setMore((current) => ({
          ...current,
          [categoryId]: Math.max(0, page.total - ((section?.items.length ?? 0) + page.items.length)),
        }));
      } catch {
        setStatus('error');
      }
    },
    [layout.columns, vendorId],
  );

  const dismissOutcome = useCallback(() => setOutcome(null), []);

  return {
    status,
    layout: status === 'ready' ? layout : emptyLayout,
    categories,
    query,
    drag,
    confirm,
    sheet,
    moveDialog,
    outcome,
    busy,
    priceDrafts,
    priceProblem,
    priceCount,
    more,
    setQuery,
    reload,
    startPress,
    pressMove,
    pressEnd,
    cancelDrag,
    askMove,
    askArchive,
    confirmSend,
    dismissConfirm: () => setConfirm(null),
    openSheet,
    closeSheet,
    editSheet,
    submitSheet,
    openMoveDialog,
    chooseMove,
    closeMoveDialog,
    showMore,
    dismissOutcome,
    openPrices,
    closePrices,
    setPrice,
    sendPrices,
  };
}
