'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { adminOrdersRepository } from '../data/mock-orders-repository';
import { ORDERS_PAGE_SIZE, type AdminOrderRow, type OrderStatusStep } from '../domain/orders';

export interface AdminOrdersState {
  status: 'loading' | 'error' | 'ready';
  steps: OrderStatusStep[];
  /** Selected status code, null for all. */
  statusCode: string | null;
  rows: AdminOrderRow[];
  hasMore: boolean;
  loadingMore: boolean;
  selectStatus: (code: string | null) => void;
  loadMore: () => void;
  reload: () => void;
}

/**
 * Orders list logic: the status steps load once, then pages of rows are read
 * with a cursor. Changing the filter starts again from the newest page.
 */
export function useAdminOrders(): AdminOrdersState {
  const [steps, setSteps] = useState<OrderStatusStep[]>([]);
  const [statusCode, setStatusCode] = useState<string | null>(null);
  const [rows, setRows] = useState<AdminOrderRow[]>([]);
  const [cursor, setCursor] = useState<string | null>(null);
  const [status, setStatus] = useState<AdminOrdersState['status']>('loading');
  const [loadingMore, setLoadingMore] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  // A filter change or reload makes older answers stale; they are dropped.
  const generation = useRef(0);

  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    generation.current += 1;
    const mine = generation.current;
    setStatus('loading');
    Promise.all([
      adminOrdersRepository.statuses(),
      adminOrdersRepository.page({ statusCode, cursor: null, size: ORDERS_PAGE_SIZE }),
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
  }, [statusCode, reloadKey]);

  const loadMore = useCallback(() => {
    if (cursor === null || loadingMore) return;
    const mine = generation.current;
    setLoadingMore(true);
    adminOrdersRepository
      .page({ statusCode, cursor, size: ORDERS_PAGE_SIZE })
      .then((page) => {
        if (generation.current !== mine) return;
        setRows((current) => [...current, ...page.rows]);
        setCursor(page.nextCursor);
      })
      .catch(() => {
        if (generation.current === mine) setStatus('error');
      })
      .finally(() => setLoadingMore(false));
  }, [cursor, loadingMore, statusCode]);

  return {
    status,
    steps,
    statusCode,
    rows,
    hasMore: cursor !== null,
    loadingMore,
    selectStatus: setStatusCode,
    loadMore,
    reload,
  };
}
