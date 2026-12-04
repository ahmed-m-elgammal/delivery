'use client';

import { useCallback, useState } from 'react';
import { menuRepository } from '../data';
import type { MenuCategory, MenuPage } from '../domain/menu';
import { useMenuPages, type MenuStatus } from './useMenuPages';

export interface MenuState {
  page: MenuPage;
  status: MenuStatus;
  categories: MenuCategory[];
  categoryId: string | null;
  query: string;
  /** True after a stock switch the server refused; the switch was put back. */
  stockFailed: boolean;
  setCategory: (categoryId: string | null) => void;
  setQuery: (query: string) => void;
  nextPage: () => void;
  previousPage: () => void;
  retry: () => void;
  toggleItem: (id: string) => void;
}

/**
 * Menu screen state. The in-stock switch is live at once (set_item_availability,
 * no approval): it flips on screen, is written, and flips back with a notice if
 * the server says no, so the screen never claims an item is on when it is off.
 */
export function useMenu(vendorId: string | null): MenuState {
  const pages = useMenuPages(vendorId, true);
  const [stockFailed, setStockFailed] = useState(false);
  const { patchItem, page } = pages;

  const toggleItem = useCallback(
    (id: string) => {
      const item = page.items.find((entry) => entry.id === id);
      if (!item) return;
      const next = !item.available;
      setStockFailed(false);
      patchItem(id, (current) => ({ ...current, available: next }));
      menuRepository.setAvailability(id, next).catch(() => {
        patchItem(id, (current) => ({ ...current, available: !next }));
        setStockFailed(true);
      });
    },
    [page.items, patchItem],
  );

  return {
    page,
    status: pages.status,
    categories: pages.categories,
    categoryId: pages.categoryId,
    query: pages.query,
    stockFailed,
    setCategory: pages.setCategory,
    setQuery: pages.setQuery,
    nextPage: pages.nextPage,
    previousPage: pages.previousPage,
    retry: pages.reload,
    toggleItem,
  };
}
