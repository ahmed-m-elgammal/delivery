'use client';

import { useCallback, useEffect, useState } from 'react';
import { MenuError, menuRepository } from '@/features/menu/data';
import { detailsReady, type MenuCategory, type MenuItem } from '@/features/menu/domain/menu';

export type DetailsOutcome = 'sent' | 'alreadyPending' | 'failed';

export interface ItemDetailsState {
  categories: MenuCategory[];
  /** The item whose details panel is open, or null. */
  editing: MenuItem | null;
  nameAr: string;
  nameEn: string;
  categoryId: string | null;
  /** The preparation switch for the open item, as it would be after approval. */
  needsPreparation: boolean;
  /** Archive confirmation is showing for the open item. */
  confirmingRemove: boolean;
  busy: boolean;
  outcome: DetailsOutcome | null;
  canSend: boolean;
  open: (item: MenuItem) => void;
  close: () => void;
  setNameAr: (value: string) => void;
  setNameEn: (value: string) => void;
  setCategoryId: (value: string | null) => void;
  togglePreparation: () => void;
  send: () => void;
  askRemove: () => void;
  cancelRemove: () => void;
  confirmRemove: () => void;
}

/**
 * Rename, move to another category, switch preparation off or on, or remove one
 * existing item. Each is queued for admin approval exactly like a price change;
 * nothing here writes a live row. Removal is an archive on the server: past
 * orders keep the item.
 */
export function useItemDetails(vendorId: string | null, onQueued: () => void): ItemDetailsState {
  const [categories, setCategories] = useState<MenuCategory[]>([]);
  const [editing, setEditing] = useState<MenuItem | null>(null);
  const [nameAr, setNameAr] = useState('');
  const [nameEn, setNameEn] = useState('');
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [needsPreparation, setNeedsPreparation] = useState(true);
  const [confirmingRemove, setConfirmingRemove] = useState(false);
  const [busy, setBusy] = useState(false);
  const [outcome, setOutcome] = useState<DetailsOutcome | null>(null);

  useEffect(() => {
    if (!vendorId) return;
    let live = true;
    menuRepository
      .categories(vendorId)
      .then((rows) => live && setCategories(rows))
      .catch(() => live && setCategories([]));
    return () => {
      live = false;
    };
  }, [vendorId]);

  const open = useCallback((item: MenuItem) => {
    setEditing(item);
    setNameAr(item.nameAr);
    setNameEn(item.nameEn);
    setCategoryId(item.categoryId);
    setNeedsPreparation(item.needsPreparation);
    setConfirmingRemove(false);
    setOutcome(null);
  }, []);

  const close = useCallback(() => {
    setEditing(null);
    setConfirmingRemove(false);
  }, []);

  const submit = useCallback(
    (edit: Parameters<typeof menuRepository.submitItemEdit>[1]) => {
      if (!vendorId || busy) return;
      setBusy(true);
      void (async () => {
        try {
          await menuRepository.submitItemEdit(vendorId, edit);
          setOutcome('sent');
          setEditing(null);
          setConfirmingRemove(false);
          onQueued();
        } catch (error) {
          setOutcome(error instanceof MenuError && error.code === 'alreadyPending' ? 'alreadyPending' : 'failed');
          setConfirmingRemove(false);
        }
        setBusy(false);
      })();
    },
    [vendorId, busy, onQueued],
  );

  const changed =
    editing !== null &&
    (nameAr.trim() !== editing.nameAr ||
      nameEn.trim() !== editing.nameEn ||
      categoryId !== editing.categoryId ||
      needsPreparation !== editing.needsPreparation);
  const canSend = editing !== null && changed && detailsReady(nameAr, nameEn) && !busy;

  const send = useCallback(() => {
    if (!editing || !canSend) return;
    submit({
      kind: 'details',
      itemId: editing.id,
      nameAr,
      nameEn,
      categoryId,
      // only the switch the vendor actually moved is part of the proposal
      needsPreparation: needsPreparation === editing.needsPreparation ? null : needsPreparation,
    });
  }, [editing, canSend, submit, nameAr, nameEn, categoryId, needsPreparation]);

  const confirmRemove = useCallback(() => {
    if (editing) submit({ kind: 'archive', itemId: editing.id });
  }, [editing, submit]);

  return {
    categories,
    editing,
    nameAr,
    nameEn,
    categoryId,
    needsPreparation,
    confirmingRemove,
    busy,
    outcome,
    canSend,
    open,
    close,
    setNameAr,
    setNameEn,
    setCategoryId,
    togglePreparation: () => setNeedsPreparation((value) => !value),
    send,
    askRemove: () => setConfirmingRemove(true),
    cancelRemove: () => setConfirmingRemove(false),
    confirmRemove,
  };
}
