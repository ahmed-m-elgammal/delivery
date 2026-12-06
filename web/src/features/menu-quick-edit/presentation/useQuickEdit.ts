'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import { MenuError, menuRepository } from '@/features/menu/data';
import type { MenuItem, MenuPage } from '@/features/menu/domain/menu';
import { useMenuPages, type MenuStatus } from '@/features/menu/presentation/useMenuPages';
import { useItemDetails, type ItemDetailsState } from './useItemDetails';
import {
  NO_EDITS,
  checkPrice,
  pendingChanges,
  priceEdits,
  withEdits,
  type EditOverlay,
  type PendingChanges,
} from '../domain/quickEdit';

export type SaveOutcome =
  | { kind: 'saved'; stock: number; prices: number }
  | { kind: 'failed' }
  | { kind: 'alreadyPending' };

export interface QuickEditState {
  page: MenuPage;
  status: MenuStatus;
  query: string;
  /** Text typed in a price box that is not a good price yet, by size id. */
  drafts: Record<string, string>;
  changes: PendingChanges;
  saving: boolean;
  /** Rename, category move and removal of one item; all go to approval. */
  details: ItemDetailsState;
  /** Result of the last Save, until the next edit. */
  outcome: SaveOutcome | null;
  setQuery: (query: string) => void;
  nextPage: () => void;
  previousPage: () => void;
  retry: () => void;
  editPrice: (variantId: string, text: string) => void;
  resetPrice: (variantId: string) => void;
  toggleItem: (itemId: string) => void;
  save: () => void;
  discard: () => void;
}

/**
 * Quick-edit grid state. Edits are an overlay on the saved rows, so they
 * survive paging and searching. A good price lands in the overlay when typed;
 * a bad one stays as a draft with an error and blocks Save. Save writes stock
 * changes live and queues price changes for approval, then reads the page
 * again so the grid shows what the server holds.
 */
export function useQuickEdit(vendorId: string | null): QuickEditState {
  const pages = useMenuPages(vendorId, false);
  const [known, setKnown] = useState<Record<string, MenuItem>>({});
  const [overlay, setOverlay] = useState<EditOverlay>(NO_EDITS);
  const [drafts, setDrafts] = useState<Record<string, string>>({});
  const [saving, setSaving] = useState(false);
  const [outcome, setOutcome] = useState<SaveOutcome | null>(null);
  const { reload } = pages;
  const details = useItemDetails(vendorId, reload);

  // every row the vendor has seen, so changes on an earlier page still count
  useEffect(() => {
    setKnown((current) => {
      const next = { ...current };
      for (const item of pages.page.items) next[item.id] = item;
      return next;
    });
  }, [pages.page.items]);

  const knownItems = useMemo(() => Object.values(known), [known]);
  const changes = useMemo(() => pendingChanges(knownItems, overlay), [knownItems, overlay]);
  const page = useMemo(
    () => ({ ...pages.page, items: pages.page.items.map((item) => withEdits(item, overlay)) }),
    [pages.page, overlay],
  );

  const variantPrice = useCallback(
    (variantId: string) => {
      for (const item of knownItems) {
        const variant = item.variants.find((entry) => entry.id === variantId);
        if (variant) return variant.pricePiasters;
      }
      return null;
    },
    [knownItems],
  );

  const editPrice = useCallback(
    (variantId: string, text: string) => {
      setOutcome(null);
      const result = checkPrice(text, parsePricePiasters);
      if (result.ok) {
        setOverlay((current) => {
          const { [variantId]: _old, ...rest } = current.prices;
          const same = variantPrice(variantId) === result.piasters;
          return { ...current, prices: same ? rest : { ...rest, [variantId]: result.piasters } };
        });
      }
      setDrafts((current) => ({ ...current, [variantId]: text }));
    },
    [variantPrice],
  );

  const resetPrice = useCallback((variantId: string) => {
    setOverlay((current) => {
      const { [variantId]: _removed, ...rest } = current.prices;
      return { ...current, prices: rest };
    });
    setDrafts(({ [variantId]: _removed, ...rest }) => rest);
  }, []);

  const toggleItem = useCallback(
    (itemId: string) => {
      setOutcome(null);
      const saved = known[itemId];
      if (!saved) return;
      setOverlay((current) => {
        const now = current.stock[itemId] ?? saved.available;
        const { [itemId]: _old, ...rest } = current.stock;
        return { ...current, stock: now === !saved.available ? rest : { ...rest, [itemId]: !now } };
      });
    },
    [known],
  );

  const discard = useCallback(() => {
    setOverlay(NO_EDITS);
    setDrafts({});
    setOutcome(null);
  }, []);

  const save = useCallback(() => {
    if (!vendorId || saving) return;
    setSaving(true);
    void (async () => {
      const left: EditOverlay = { prices: { ...overlay.prices }, stock: { ...overlay.stock } };
      let failed = false;
      let alreadyPending = false;
      let stockDone = 0;
      for (const id of changes.stockIds) {
        try {
          await menuRepository.setAvailability(id, overlay.stock[id]);
          delete left.stock[id];
          stockDone += 1;
        } catch {
          failed = true;
        }
      }
      const edits = priceEdits(knownItems, overlay);
      try {
        await menuRepository.submitPriceEdits(vendorId, edits);
        for (const edit of edits) for (const variant of edit.variants) delete left.prices[variant.id];
      } catch (error) {
        if (error instanceof MenuError && error.code === 'alreadyPending') alreadyPending = true;
        else failed = true;
      }
      setOverlay(left);
      setDrafts((current) =>
        Object.fromEntries(Object.entries(current).filter(([id]) => id in left.prices)),
      );
      setOutcome(
        alreadyPending
          ? { kind: 'alreadyPending' }
          : failed
            ? { kind: 'failed' }
            : { kind: 'saved', stock: stockDone, prices: edits.length },
      );
      setSaving(false);
      reload();
    })();
  }, [vendorId, saving, overlay, changes.stockIds, knownItems, reload]);

  return {
    page,
    status: pages.status,
    query: pages.query,
    drafts,
    changes,
    saving,
    details,
    outcome,
    setQuery: pages.setQuery,
    nextPage: pages.nextPage,
    previousPage: pages.previousPage,
    retry: pages.reload,
    editPrice,
    resetPrice,
    toggleItem,
    save,
    discard,
  };
}
