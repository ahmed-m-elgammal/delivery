'use client';

import { useCallback, useMemo, useState } from 'react';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import { MENU_ITEMS, menuPage, type MenuItem, type MenuPage } from '@/features/menu/domain/menu';
import { checkPrice, pendingChanges, type PendingChanges } from '../domain/quickEdit';

export interface QuickEditState {
  page: MenuPage;
  query: string;
  /** Text a vendor typed in a price box that is not a good price yet, by item id. */
  drafts: Record<string, string>;
  changes: PendingChanges;
  /** True right after Save, until the next edit. */
  justSaved: boolean;
  setQuery: (query: string) => void;
  nextPage: () => void;
  previousPage: () => void;
  editPrice: (id: string, text: string) => void;
  resetPrice: (id: string) => void;
  toggleItem: (id: string) => void;
  save: () => void;
  discard: () => void;
}

/**
 * Quick-edit grid state. A good price lands in the item the moment it is typed,
 * so the change count and Save are always current; a bad one stays as a draft
 * with an error and blocks Save. Save records the new baseline here; the write
 * to the menu API comes with the API, like the rest of the menu screens.
 */
export function useQuickEdit(): QuickEditState {
  const [saved, setSaved] = useState<MenuItem[]>(MENU_ITEMS);
  const [items, setItems] = useState<MenuItem[]>(MENU_ITEMS);
  const [drafts, setDrafts] = useState<Record<string, string>>({});
  const [query, setQueryState] = useState('');
  const [page, setPage] = useState(1);
  const [justSaved, setJustSaved] = useState(false);

  const setQuery = useCallback((next: string) => {
    setQueryState(next);
    setPage(1);
  }, []);

  const editPrice = useCallback((id: string, text: string) => {
    setJustSaved(false);
    const result = checkPrice(text, parsePricePiasters);
    if (result.ok) {
      setItems((current) =>
        current.map((item) => (item.id === id ? { ...item, pricePiasters: result.piasters } : item)),
      );
    }
    setDrafts((current) => ({ ...current, [id]: text }));
  }, []);

  const resetPrice = useCallback(
    (id: string) => {
      const original = saved.find((item) => item.id === id);
      if (original) {
        setItems((current) =>
          current.map((item) => (item.id === id ? { ...item, pricePiasters: original.pricePiasters } : item)),
        );
      }
      setDrafts(({ [id]: _removed, ...rest }) => rest);
    },
    [saved],
  );

  const toggleItem = useCallback((id: string) => {
    setJustSaved(false);
    setItems((current) =>
      current.map((item) => (item.id === id ? { ...item, available: !item.available } : item)),
    );
  }, []);

  const save = useCallback(() => {
    setSaved(items);
    setDrafts({});
    setJustSaved(true);
  }, [items]);

  const discard = useCallback(() => {
    setItems(saved);
    setDrafts({});
    setJustSaved(false);
  }, [saved]);

  const visible = useMemo(() => menuPage(items, null, query, page), [items, query, page]);
  const changes = useMemo(() => pendingChanges(saved, items), [saved, items]);

  return {
    page: visible,
    query,
    drafts,
    changes,
    justSaved,
    setQuery,
    nextPage: () => setPage(visible.page + 1),
    previousPage: () => setPage(Math.max(1, visible.page - 1)),
    editPrice,
    resetPrice,
    toggleItem,
    save,
    discard,
  };
}
