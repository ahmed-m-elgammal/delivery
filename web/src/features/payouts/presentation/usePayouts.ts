'use client';

import { useCallback, useEffect, useState } from 'react';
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
  totals: AccountTotals;
  adjustments: Adjustment[];
  settlements: Settlement[];
  /** The statement rows on screen right now, newest first. */
  visible: StatementRow[];
  hasMore: boolean;
  loadingMore: boolean;
  loadMore: () => void;
  reload: () => void;
}

const EMPTY_TOTALS: AccountTotals = { foodPiasters: 0, adjustmentPiasters: 0, settledPiasters: 0, balancePiasters: 0 };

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
  const [loadingMore, setLoadingMore] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    if (!vendorId) return undefined;
    let cancelled = false;
    setStatus('loading');
    payoutsRepository
      .read(vendorId, null)
      .then((first) => {
        if (cancelled) return;
        setPage(first);
        setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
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
      .then((older) => setPage((current) => (current ? appendPage(current, older) : current)))
      .catch(() => setStatus('error'))
      .finally(() => setLoadingMore(false));
  }, [vendorId, page, loadingMore]);

  return {
    status,
    totals: page?.totals ?? EMPTY_TOTALS,
    adjustments: page?.adjustments ?? [],
    settlements: page?.settlements ?? [],
    visible: page?.rows ?? [],
    hasMore: (page?.entryCount ?? 0) >= PAYOUTS_PAGE_SIZE,
    loadingMore,
    loadMore,
    reload,
  };
}
