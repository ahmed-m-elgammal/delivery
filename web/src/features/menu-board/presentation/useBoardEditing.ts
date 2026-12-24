'use client';

import { useCallback, useState } from 'react';
import { MenuError, menuRepository } from '@/features/menu/data';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import type { ItemEdit, MenuCategory, MenuItem } from '@/features/menu/domain/menu';
import { draftFor, sheetEdit, type SheetDraft, type SheetProblem } from '../domain/itemSheet';
import { useBoardDrag, type DragState, type DropDecision } from './useBoardDrag';
import { useBulkPrices } from './useBulkPrices';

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

export interface BoardEditing {
  drag: DragState | null;
  confirm: BoardConfirm | null;
  sheet: SheetState | null;
  moveDialog: MoveDialogState | null;
  outcome: BoardOutcome | null;
  busy: boolean;
  priceDrafts: Record<string, string> | null;
  priceProblem: 'badPrice' | 'noChange' | null;
  priceCount: number;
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
  dismissOutcome: () => void;
  openPrices: () => void;
  closePrices: () => void;
  setPrice: (itemId: string, text: string) => void;
  sendPrices: () => void;
}

/**
 * Everything the grid does to an item that already exists: open it, move it to
 * another catalog, remove it, change its price. Nothing here writes a live row:
 * a move, a rename and a removal are pending item_edits rows an admin approves,
 * and the price list queues one row per item.
 */
export function useBoardEditing({
  vendorId,
  categories,
  items,
  reload,
  blocked,
}: {
  vendorId: string | null;
  categories: MenuCategory[];
  items: MenuItem[];
  reload: () => void;
  /** True while the grid is filtered: a carried card would land on a hidden catalog. */
  blocked: boolean;
}): BoardEditing {
  const [confirm, setConfirm] = useState<BoardConfirm | null>(null);
  const [sheet, setSheet] = useState<SheetState | null>(null);
  const [moveDialog, setMoveDialog] = useState<MoveDialogState | null>(null);
  const [outcome, setOutcome] = useState<BoardOutcome | null>(null);
  const [busy, setBusy] = useState(false);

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
        reload();
      })();
    },
    [busy, categories, reload, vendorId],
  );

  // --- the press that becomes a drag -------------------------------------
  const handleDecision = useCallback((decision: DropDecision) => {
    if (decision.kind === 'move') setConfirm({ decision: { kind: 'move', item: decision.item, to: decision.to } });
    else if (decision.kind === 'alreadyPending') setOutcome({ kind: 'alreadyPending' });
    else setOutcome({ kind: 'nothing' });
  }, []);

  const { drag, startPress, pressMove, pressEnd, cancelDrag } = useBoardDrag({
    categories,
    blocked,
    onPickUp: () => setOutcome(null),
    onTap: () => setOutcome(null),
    onDecision: handleDecision,
  });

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
  const { priceDrafts, priceProblem, priceCount, openPrices, closePrices, setPrice, sendPrices } =
    useBulkPrices({
      vendorId,
      items,
      busy,
      setBusy,
      onOpen: () => setOutcome(null),
      onDone: async (count, failed) => {
        setOutcome({ kind: 'queuedPrices', count, failed });
        reload();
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
  const dismissOutcome = useCallback(() => setOutcome(null), []);

  return {
    drag,
    confirm,
    sheet,
    moveDialog,
    outcome,
    busy,
    priceDrafts,
    priceProblem,
    priceCount,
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
    dismissOutcome,
    openPrices,
    closePrices,
    setPrice,
    sendPrices,
  };
}
