'use client';

import { useCallback, useMemo, useState } from 'react';
import {
  ADJUSTMENTS,
  SETTLEMENTS,
  STATEMENT_PAGE_SIZE,
  STATEMENT_ROWS,
  accountTotals,
  type AccountTotals,
  type Adjustment,
  type Settlement,
  type StatementRow,
} from '../domain/payouts';

export interface PayoutsState {
  totals: AccountTotals;
  adjustments: Adjustment[];
  settlements: Settlement[];
  /** The statement rows on screen right now, newest first. */
  visible: StatementRow[];
  hasMore: boolean;
  loadMore: () => void;
}

/**
 * Payouts screen state.
 *
 * The statement is read a page at a time, the same shape a paged read from the
 * server will have, so a long history does not turn into one endless list. The
 * totals always cover every row, not just the page on screen: the balance is the
 * answer the vendor came for.
 */
export function usePayouts(): PayoutsState {
  const [visibleCount, setVisibleCount] = useState(STATEMENT_PAGE_SIZE);

  const loadMore = useCallback(() => {
    setVisibleCount((current) => Math.min(current + STATEMENT_PAGE_SIZE, STATEMENT_ROWS.length));
  }, []);

  return {
    totals: useMemo(() => accountTotals(STATEMENT_ROWS, ADJUSTMENTS, SETTLEMENTS), []),
    adjustments: ADJUSTMENTS,
    settlements: SETTLEMENTS,
    visible: useMemo(() => STATEMENT_ROWS.slice(0, visibleCount), [visibleCount]),
    hasMore: visibleCount < STATEMENT_ROWS.length,
    loadMore,
  };
}
