'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { ordersRepository } from '../data';
import { cairoToday, shiftDay, type OrderDay } from '../domain/history';
import {
  EMPTY_FILTER,
  WEEK_DAYS,
  filterRows,
  mergeDays,
  windowDays,
  type HistoryFilter,
  type HistoryPeriod,
} from '../domain/history-filter';

export interface OrderHistoryState {
  /** The last day of the window: the chosen day, or the end of the week. */
  day: string;
  period: HistoryPeriod;
  filter: HistoryFilter;
  data: OrderDay | null;
  /** The rows that match the filter; the totals in `data` stay the whole window's. */
  rows: OrderDay['rows'];
  setPeriod: (period: HistoryPeriod) => void;
  setFilter: (patch: Partial<HistoryFilter>) => void;
  loading: boolean;
  error: string | null;
  /** A reload failed while a day is on screen: the day stays and says it may be old. */
  stale: boolean;
  setDay: (day: string) => void;
  step: (deltaDays: number) => void;
  goToday: () => void;
  reload: () => void;
}

/**
 * One day at a time, read from vendor_order_history (0058). The day is a Cairo
 * calendar day, the same one the branch's till works on, and there is no poll:
 * a day is read when the screen opens and when the vendor moves to another.
 */
export function useOrderHistory(branchId: string): OrderHistoryState {
  const [day, setDay] = useState<string>(() => cairoToday(Date.now()));
  const [period, setPeriod] = useState<HistoryPeriod>('day');
  const [filter, setFilterState] = useState<HistoryFilter>(EMPTY_FILTER);
  const [data, setData] = useState<OrderDay | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    if (!branchId) return undefined;
    let alive = true;
    setLoading(true);
    setError(null);
    Promise.all(windowDays(day, period).map((one) => ordersRepository.history(branchId, one)))
      .then((pages) => (pages.length === 1 ? pages[0] : mergeDays(pages, day)))
      .then((page) => {
        if (alive) setData(page);
      })
      .catch(() => {
        if (alive) setError('load-failed');
      })
      .finally(() => {
        if (alive) setLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [branchId, day, period, reloadKey]);

  const setFilter = useCallback(
    (patch: Partial<HistoryFilter>) => setFilterState((current) => ({ ...current, ...patch })),
    [],
  );
  const rows = useMemo(() => filterRows(data?.rows ?? [], filter), [data, filter]);

  const step = useCallback(
    (deltaDays: number) =>
      setDay((current) => shiftDay(current, deltaDays * (period === 'week' ? WEEK_DAYS : 1))),
    [period],
  );
  const goToday = useCallback(() => setDay(cairoToday(Date.now())), []);

  return {
    day,
    period,
    filter,
    data,
    rows,
    setPeriod,
    setFilter,
    loading,
    error,
    setDay,
    step,
    goToday,
    stale: error !== null && data !== null,
    reload: () => setReloadKey((key) => key + 1),
  };
}
