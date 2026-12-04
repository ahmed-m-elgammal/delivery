'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { adminOrdersRepository } from '../data';
import type { OrderActions } from '../domain/order-actions';
import { NO_SEARCH, isSearching, periodReversed, type OrdersSearch } from '../domain/orders-search';
import { ORDERS_PAGE_SIZE, type AdminOrderRow, type OrderStatusStep } from '../domain/orders';
import { useOrderActions } from './useOrderActions';

export interface AdminOrdersState {
  status: 'loading' | 'error' | 'ready';
  steps: OrderStatusStep[];
  /** Selected status code, null for all. */
  statusCode: string | null;
  /** Period, kind and text as typed; text waits a moment before it is sent. */
  search: OrdersSearch;
  /** The period reads backwards: nothing is asked of the server. */
  reversed: boolean;
  searching: boolean;
  setSearch: (patch: Partial<OrdersSearch>) => void;
  clearSearch: () => void;
  rows: AdminOrderRow[];
  hasMore: boolean;
  loadingMore: boolean;
  selectStatus: (code: string | null) => void;
  loadMore: () => void;
  reload: () => void;
  /** The writes the cards can ask for; the list takes the server's answer. */
  actions: OrderActions;
}

/** Typing waits this long before the server is asked. */
const QUERY_DEBOUNCE_MS = 350;

/**
 * Orders list logic: the status steps load once, then pages of rows are read
 * with a cursor. Changing the filter starts again from the newest page.
 */
export function useAdminOrders(): AdminOrdersState {
  const [steps, setSteps] = useState<OrderStatusStep[]>([]);
  const [statusCode, setStatusCode] = useState<string | null>(null);
  const [search, setSearchState] = useState<OrdersSearch>(NO_SEARCH);
  const [sentQuery, setSentQuery] = useState('');
  const [rows, setRows] = useState<AdminOrderRow[]>([]);
  const [cursor, setCursor] = useState<string | null>(null);
  const [status, setStatus] = useState<AdminOrdersState['status']>('loading');
  const [loadingMore, setLoadingMore] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  // A filter change or reload makes older answers stale; they are dropped.
  const generation = useRef(0);

  useEffect(() => {
    const timer = window.setTimeout(() => setSentQuery(search.query), QUERY_DEBOUNCE_MS);
    return () => window.clearTimeout(timer);
  }, [search.query]);
  const sent = useMemo<OrdersSearch>(
    () => ({ ...search, query: sentQuery }),
    [search.from, search.to, search.fulfilment, sentQuery], // eslint-disable-line react-hooks/exhaustive-deps
  );
  const reversed = periodReversed(search);
  const setSearch = useCallback(
    (patch: Partial<OrdersSearch>) => setSearchState((current) => ({ ...current, ...patch })),
    [],
  );
  const clearSearch = useCallback(() => {
    setSearchState(NO_SEARCH);
    setSentQuery('');
  }, []);

  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  const applyChanged = useCallback(
    (changed: AdminOrderRow) =>
      setRows((current) =>
        current
          .map((row) => (row.id === changed.id ? changed : row))
          .filter((row) => statusCode === null || row.statusCode === statusCode),
      ),
    [statusCode],
  );
  const actions = useOrderActions(applyChanged);

  useEffect(() => {
    generation.current += 1;
    const mine = generation.current;
    if (periodReversed(sent)) {
      setRows([]);
      setCursor(null);
      setStatus('ready');
      return;
    }
    setStatus('loading');
    Promise.all([
      adminOrdersRepository.statuses(),
      adminOrdersRepository.page({ statusCode, cursor: null, size: ORDERS_PAGE_SIZE, search: sent }),
    ])
      .then(([loadedSteps, page]) => {
        if (generation.current !== mine) return;
        setSteps(loadedSteps);
        setRows(page.rows);
        setCursor(page.nextCursor);
        setStatus('ready');
      })
      .catch(() => {
        if (generation.current === mine) setStatus('error');
      });
  }, [statusCode, sent, reloadKey]);

  const loadMore = useCallback(() => {
    if (cursor === null || loadingMore) return;
    const mine = generation.current;
    setLoadingMore(true);
    adminOrdersRepository
      .page({ statusCode, cursor, size: ORDERS_PAGE_SIZE, search: sent })
      .then((page) => {
        if (generation.current !== mine) return;
        setRows((current) => [...current, ...page.rows]);
        setCursor(page.nextCursor);
      })
      .catch(() => {
        if (generation.current === mine) setStatus('error');
      })
      .finally(() => setLoadingMore(false));
  }, [cursor, loadingMore, statusCode, sent]);

  return {
    status,
    steps,
    statusCode,
    search,
    reversed,
    searching: isSearching(search),
    setSearch,
    clearSearch,
    rows,
    hasMore: cursor !== null,
    loadingMore,
    selectStatus: setStatusCode,
    loadMore,
    reload,
    actions,
  };
}
