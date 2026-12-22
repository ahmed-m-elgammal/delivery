'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure, isNotAllowed } from '@/components/ui/stale-state';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { payoutsRepository } from '../data';
import {
  PAYOUTS_PAGE_SIZE,
  appendPage,
  type AccountTotals,
  type Adjustment,
  type Settlement,
  type StatementRow,
} from '../domain/payouts';
import type { PayoutsPage } from '../domain/payouts';

export interface PayoutsState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while the ledger is on screen: it stays and says it may be old. */
  stale: boolean;
  /** The next page failed to load. Nothing on screen is old; the page is missing. */
  moreFailed: boolean;
  totals: AccountTotals;
  adjustments: Adjustment[];
  settlements: Settlement[];
  /** The last payout that went out, even when it is not on the page on screen. */
  lastSettlement: Settlement | null;
  /** The statement rows on screen right now, newest first. */
  visible: StatementRow[];
  hasMore: boolean;
  loadingMore: boolean;
  loadMore: () => void;
  reload: () => void;
}

const EMPTY_TOTALS: AccountTotals = {
  foodPiasters: 0,
  refusalPiasters: 0,
  adjustmentPiasters: 0,
  settledPiasters: 0,
  balancePiasters: 0,
};

/**
 * Payouts screen state, on the signed-in vendor's real ledger. The ledger is read
 * a page at a time, so a long history does not become one endless list. The
 * totals come from the server and always cover every entry.
 */
export function usePayouts(): PayoutsState {
  const { vendor } = useVendorSession();
  const vendorId = vendor?.id ?? null;
  const [page, setPage] = useState<PayoutsPage | null>(null);
  const [status, setStatus] = useState<PayoutsState['status']>('loading');
  const [stale, setStale] = useState(false);
  const [moreFailed, setMoreFailed] = useState(false);
  const ledgerShown = useRef(false);
  ledgerShown.current = page !== null;
  const [loadingMore, setLoadingMore] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    if (!vendorId) return undefined;
    let cancelled = false;
    if (!ledgerShown.current) setStatus('loading');
    payoutsRepository
      .read(vendorId, null)
      .then((first) => {
        if (cancelled) return;
        setPage(first);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        const next = afterFailure(ledgerShown.current, isNotAllowed(error) ? 'notAllowed' : 'failed');
        setStatus(next.status);
        setStale(next.stale);
      });
    return () => {
      cancelled = true;
    };
  }, [vendorId, reloadKey]);

  const loadMore = useCallback(() => {
    if (!vendorId || !page || loadingMore || page.cursor === null) return;
    setLoadingMore(true);
    payoutsRepository
      .read(vendorId, page.cursor)
      .then((older) => {
        setPage((current) => (current ? appendPage(current, older) : current));
        setMoreFailed(false);
      })
      // the ledger on screen is current; the next page never arrived
      .catch(() => setMoreFailed(true))
      .finally(() => setLoadingMore(false));
  }, [vendorId, page, loadingMore]);

  return {
    status,
    stale,
    moreFailed,
    totals: page?.totals ?? EMPTY_TOTALS,
    adjustments: page?.adjustments ?? [],
    settlements: page?.settlements ?? [],
    lastSettlement: page?.lastSettlement ?? null,
    visible: page?.rows ?? [],
    hasMore: (page?.entryCount ?? 0) >= PAYOUTS_PAGE_SIZE,
    loadingMore,
    loadMore,
    reload,
  };
}
