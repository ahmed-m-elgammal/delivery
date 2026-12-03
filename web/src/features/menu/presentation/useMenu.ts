'use client';

import { useCallback, useMemo, useState } from 'react';
import { MENU_ITEMS, menuPage, type MenuItem, type MenuPage } from '../domain/menu';

export interface MenuState {
  page: MenuPage;
  categoryId: string | null;
  query: string;
  outOfStockCount: number;
  setCategory: (categoryId: string | null) => void;
  setQuery: (query: string) => void;
  nextPage: () => void;
  previousPage: () => void;
  toggleItem: (id: string) => void;
}

/**
 * Menu screen state. Turning an item off writes the item's availability row
 * through the API; here it flips local state so the review build shows both
 * states, and the filter and paging run over the fixture the way the server
 * query will run over the table.
 */
export function useMenu(): MenuState {
  const [items, setItems] = useState<MenuItem[]>(MENU_ITEMS);
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(1);

  const changeCategory = useCallback((next: string | null) => {
    setCategoryId(next);
    setPage(1);
  }, []);

  const changeQuery = useCallback((next: string) => {
    setQuery(next);
    setPage(1);
  }, []);

  const toggleItem = useCallback((id: string) => {
    setItems((current) =>
      current.map((item) => (item.id === id ? { ...item, available: !item.available } : item)),
    );
  }, []);

  const visible = useMemo(
    () => menuPage(items, categoryId, query, page),
    [items, categoryId, query, page],
  );

  return {
    page: visible,
    categoryId,
    query,
    outOfStockCount: items.filter((item) => !item.available).length,
    setCategory: changeCategory,
    setQuery: changeQuery,
    nextPage: () => setPage(visible.page + 1),
    previousPage: () => setPage(Math.max(1, visible.page - 1)),
    toggleItem,
  };
}
