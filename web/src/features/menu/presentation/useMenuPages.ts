'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { menuRepository } from '../data';
import {
  MENU_PAGE_SIZE,
  cursorAfter,
  pageCountFor,
  type MenuCategory,
  type MenuCursor,
  type MenuItem,
  type MenuPage,
} from '../domain/menu';

export type MenuStatus = 'loading' | 'ready' | 'error';

const SEARCH_DELAY_MS = 250;

export interface MenuPages {
  page: MenuPage;
  status: MenuStatus;
  categories: MenuCategory[];
  categoryId: string | null;
  query: string;
  setCategory: (categoryId: string | null) => void;
  setQuery: (query: string) => void;
  nextPage: () => void;
  previousPage: () => void;
  /** Reads the current page again, e.g. after a save. */
  reload: () => void;
  /** Changes one loaded item in place, without a read. */
  patchItem: (id: string, change: (item: MenuItem) => MenuItem) => void;
}

/**
 * The vendor's menu one keyset page at a time, shared by the menu list and the
 * quick-edit grid. Each page starts after the last row of the page before it;
 * going back reuses the cursor the earlier page started from. A search or
 * category change starts again at page one. A late answer to an older request
 * is dropped, so fast typing never shows stale rows.
 */
export function useMenuPages(
  vendorId: string | null,
  withCategories: boolean,
  size: number = MENU_PAGE_SIZE,
): MenuPages {
  const [categories, setCategories] = useState<MenuCategory[]>([]);
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [query, setQueryState] = useState('');
  const [searchWord, setSearchWord] = useState('');
  const [cursors, setCursors] = useState<Array<MenuCursor | null>>([null]);
  const [items, setItems] = useState<MenuItem[]>([]);
  const [total, setTotal] = useState(0);
  const [status, setStatus] = useState<MenuStatus>('loading');
  const [reloadKey, setReloadKey] = useState(0);
  const request = useRef(0);

  useEffect(() => {
    const timer = setTimeout(() => setSearchWord(query), SEARCH_DELAY_MS);
    return () => clearTimeout(timer);
  }, [query]);

  useEffect(() => {
    if (!vendorId || !withCategories) return;
    let live = true;
    menuRepository
      .categories(vendorId)
      .then((rows) => live && setCategories(rows))
      .catch(() => live && setCategories([]));
    return () => {
      live = false;
    };
  }, [vendorId, withCategories]);

  // a new filter starts again at page one
  useEffect(() => {
    setCursors([null]);
  }, [vendorId, categoryId, searchWord]);

  const cursor = cursors[cursors.length - 1] ?? null;
  useEffect(() => {
    if (!vendorId) return;
    const id = ++request.current;
    setStatus('loading');
    menuRepository
      .page({ vendorId, categoryId, query: searchWord, cursor, limit: size })
      .then((result) => {
        if (id !== request.current) return;
        setItems(result.items);
        setTotal(result.total);
        setStatus('ready');
      })
      .catch(() => {
        if (id === request.current) setStatus('error');
      });
  }, [vendorId, categoryId, searchWord, cursor, reloadKey, size]);

  const setCategory = useCallback((next: string | null) => setCategoryId(next), []);
  const setQuery = useCallback((next: string) => setQueryState(next), []);
  const nextPage = useCallback(() => {
    const after = cursorAfter(items);
    if (after) setCursors((current) => [...current, after]);
  }, [items]);
  const previousPage = useCallback(
    () => setCursors((current) => (current.length > 1 ? current.slice(0, -1) : current)),
    [],
  );
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);
  const patchItem = useCallback((id: string, change: (item: MenuItem) => MenuItem) => {
    setItems((current) => current.map((item) => (item.id === id ? change(item) : item)));
  }, []);

  const pageNumber = cursors.length;
  return {
    page: {
      items,
      total,
      size,
      page: pageNumber,
      pageCount: Math.max(pageCountFor(total, size), pageNumber),
    },
    status,
    categories,
    categoryId,
    query,
    setCategory,
    setQuery,
    nextPage,
    previousPage,
    reload,
    patchItem,
  };
}

export { MENU_PAGE_SIZE };
