'use client';

import { useCallback, useEffect, useState } from 'react';
import { ordersRepository } from '../data';
import { cairoToday, shiftDay, type OrderDay } from '../domain/history';

export interface OrderHistoryState {
  day: string;
  data: OrderDay | null;
  loading: boolean;
  error: string | null;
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
  const [data, setData] = useState<OrderDay | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    if (!branchId) return undefined;
    let alive = true;
    setLoading(true);
    setError(null);
    ordersRepository
      .history(day)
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
  }, [branchId, day, reloadKey]);

  const step = useCallback((deltaDays: number) => setDay((current) => shiftDay(current, deltaDays)), []);
  const goToday = useCallback(() => setDay(cairoToday(Date.now())), []);

  return {
    day,
    data,
    loading,
    error,
    setDay,
    step,
    goToday,
    reload: () => setReloadKey((key) => key + 1),
  };
}
