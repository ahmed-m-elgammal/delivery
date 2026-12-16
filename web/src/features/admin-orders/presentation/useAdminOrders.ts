'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { adminOpsRepository } from '@/features/admin-ops/data';
import { ordersHref } from '@/components/ui/admin-links';
import { afterFailure } from '@/components/ui/stale-state';
import { failureOf } from '../data/order-row';
import { adminOrdersRepository } from '../data';
import type { OrderActions } from '../domain/order-actions';
import { NO_SEARCH, isSearching, periodReversed, type OrdersSearch } from '../domain/orders-search';
import { ordersFromUrl, urlNarrowsOrders } from './orders-url';
import { ORDERS_PAGE_SIZE, type AdminOrderRow, type OrderStatusStep } from '../domain/orders';
import { lateByCode, type LatePart } from './plain-orders';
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
  /** A status code in the link was not one of the steps, so it was dropped. */
  droppedStatus: boolean;
  searching: boolean;
  setSearch: (patch: Partial<OrdersSearch>) => void;
  clearSearch: () => void;
  rows: AdminOrderRow[];
  /** Rows the filter matched, when the server said; the list says "5 of 42". */
  total: number | null;
  /** The worst part past its step limit, by order code, from the stuck screen's rows. */
  lateByCode: Map<string, LatePart>;
  /** A refresh failed while rows are on screen: the rows stay and say they may be old. */
  stale: boolean;
  /** The next page failed to load. Nothing on screen is old; the page is missing. */
  moreFailed: boolean;
  hasMore: boolean;
  loadingMore: boolean;
  selectStatus: (code: string | null) => void;
  /** Only the orders waiting on a confirmation call (0201). */
  held: boolean;
  selectHeld: (on: boolean) => void;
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
  const [held, setHeld] = useState(false);
  const [search, setSearchState] = useState<OrdersSearch>(NO_SEARCH);
  const [sentQuery, setSentQuery] = useState('');
  const [rows, setRows] = useState<AdminOrderRow[]>([]);
  const [total, setTotal] = useState<number | null>(null);
  const [stale, setStale] = useState(false);
  const [moreFailed, setMoreFailed] = useState(false);
  const rowsShown = useRef(0);
  rowsShown.current = rows.length;
  const [late, setLate] = useState<Map<string, LatePart>>(() => new Map());
  const [cursor, setCursor] = useState<string | null>(null);
  const [status, setStatus] = useState<AdminOrdersState['status']>('loading');
  const [loadingMore, setLoadingMore] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  // A filter change or reload makes older answers stale; they are dropped.
  const generation = useRef(0);
  // A link from another screen (a day on the overview, an order on dispatch)
  // arrives as filters in the address bar. They are read once, before the
  // first read, so the list opens already narrowed instead of asking twice.
  const [urlRead, setUrlRead] = useState(false);
  const [droppedStatus, setDroppedStatus] = useState(false);

  useEffect(() => {
    const read = ordersFromUrl(window.location.search);
    if (urlNarrowsOrders(read)) {
      setSearchState(read.search);
      setSentQuery(read.search.query);
      setStatusCode(read.statusCode);
      setHeld(read.held);
    }
    if (read.dropped) setDroppedStatus(true);
    setUrlRead(true);
  }, []);

  useEffect(() => {
    const timer = window.setTimeout(() => setSentQuery(search.query), QUERY_DEBOUNCE_MS);
    return () => window.clearTimeout(timer);
  }, [search.query]);
  const sent = useMemo<OrdersSearch>(
    () => ({ ...search, query: sentQuery }),
    [search.from, search.to, search.fulfilment, sentQuery], // eslint-disable-line react-hooks/exhaustive-deps
  );
  const reversed = periodReversed(search);
  // The held read takes no other filter, so any other filter turned on while it
  // is on turns it off: a chip that stays lit while the list ignores it is the
  // lie this screen cannot afford.
  const dropHeld = useCallback(() => {
    if (!held) return;
    setHeld(false);
    window.history.replaceState(null, '', ordersHref({}));
  }, [held]);
  const setSearch = useCallback(
    (patch: Partial<OrdersSearch>) => {
      dropHeld();
      setSearchState((current) => ({ ...current, ...patch }));
    },
    [dropHeld],
  );
  const selectStatus = useCallback(
    (code: string | null) => {
      dropHeld();
      setStatusCode(code);
    },
    [dropHeld],
  );
  const clearSearch = useCallback(() => {
    setSearchState(NO_SEARCH);
    setSentQuery('');
    setHeld(false);
    // the filters came from the address bar: drop them there too, or a reload,
    // a back button or a copied URL puts back a filter the screen no longer shows
    window.history.replaceState(null, '', ordersHref({}));
  }, []);

  // The held read takes no other filter, so turning it on clears them instead of
  // leaving chips on that the list is not applying.
  const selectHeld = useCallback((on: boolean) => {
    setHeld(on);
    if (on) {
      setSearchState(NO_SEARCH);
      setSentQuery('');
      setStatusCode(null);
    }
    window.history.replaceState(null, '', ordersHref(on ? { held: true } : {}));
  }, []);

  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  const applyChanged = useCallback(
    (changed: AdminOrderRow) =>
      setRows((current) =>
        current
          .map((row) => (row.id === changed.id ? changed : row))
          .filter((row) => statusCode === null || row.statusCode === statusCode)
          // a released order leaves the held list the moment the server says so
          .filter((row) => !held || row.needsConfirmationCall),
      ),
    [statusCode, held],
  );
  const actions = useOrderActions(applyChanged);

  useEffect(() => {
    if (!urlRead) return;
    generation.current += 1;
    const mine = generation.current;
    if (periodReversed(sent)) {
      setRows([]);
      setCursor(null);
      setStatus('ready');
      return;
    }
    if (rowsShown.current === 0) setStatus('loading');
    Promise.all([
      adminOrdersRepository.statuses(),
      adminOrdersRepository.page({ statusCode, held, cursor: null, size: ORDERS_PAGE_SIZE, search: sent }),
      // The stuck rows are the same rule the stuck screen reads: an order the
      // stuck screen lists may not read here as "nobody is stuck on it". A
      // failure costs the extra sentence, never the list.
      adminOpsRepository
        .stuckOrders()
        .then((stuck) => lateByCode(stuck.rows, stuck.asOf))
        .catch(() => new Map<string, LatePart>()),
    ])
      .then(([loadedSteps, page, lateRows]) => {
        if (generation.current !== mine) return;
        setSteps(loadedSteps);
        setRows(page.rows);
        setTotal(page.total);
        setLate(lateRows);
        setCursor(page.nextCursor);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (generation.current !== mine) return;
        const notAllowed = failureOf(error as { message?: string; code?: string }) === 'notAllowed';
        const next = afterFailure(rowsShown.current > 0, notAllowed ? 'notAllowed' : 'failed');
        setStatus(next.status);
        setStale(next.stale);
      });
  }, [statusCode, held, sent, reloadKey, urlRead]);

  // A status code that status_steps does not know is a stale or mistyped link:
  // show every status rather than an empty list that reads as "no orders".
  useEffect(() => {
    if (steps.length === 0 || statusCode === null) return;
    if (!steps.some((step) => step.code === statusCode)) {
      setStatusCode(null);
      setDroppedStatus(true);
    }
  }, [steps, statusCode]);

  const loadMore = useCallback(() => {
    if (cursor === null || loadingMore) return;
    const mine = generation.current;
    setLoadingMore(true);
    adminOrdersRepository
      .page({ statusCode, held, cursor, size: ORDERS_PAGE_SIZE, search: sent })
      .then((page) => {
        if (generation.current !== mine) return;
        setRows((current) => [...current, ...page.rows]);
        setCursor(page.nextCursor);
        setMoreFailed(false);
      })
      // the rows on screen are still current: the next page never arrived, so
      // this is a retry at the foot of the list, not a claim that the list is old
      .catch(() => {
        if (generation.current !== mine) return;
        setMoreFailed(true);
      })
      .finally(() => setLoadingMore(false));
  }, [cursor, loadingMore, statusCode, sent]);

  return {
    status,
    steps,
    statusCode,
    search,
    reversed,
    droppedStatus,
    searching: isSearching(search),
    setSearch,
    clearSearch,
    rows,
    total,
    lateByCode: late,
    stale,
    moreFailed,
    hasMore: cursor !== null,
    loadingMore,
    selectStatus,
    held,
    selectHeld,
    loadMore,
    reload,
    actions,
  };
}
