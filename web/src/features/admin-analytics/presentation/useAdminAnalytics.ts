'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { adminAnalyticsRepository } from '../data';
import {
  AnalyticsError,
  DEFAULT_PERIOD,
  type AnalyticsFailure,
  type CashPosition,
  type KpiPeriod,
  type Revenue,
  type RiderEconomics,
} from '../domain/analytics';

type Status = 'loading' | 'error' | 'ready';

export interface AdminAnalyticsState {
  /** The cash position is a snapshot: it loads once and on request, not per period. */
  cashStatus: Status;
  cash: CashPosition | null;
  /** Revenue and rider economics follow the period switch. */
  periodStatus: Status;
  revenue: Revenue | null;
  economics: RiderEconomics | null;
  period: KpiPeriod;
  failure: AnalyticsFailure | null;
  setPeriod: (period: KpiPeriod) => void;
  reload: () => void;
}

/** All analytics logic; the cards only render this state. */
export function useAdminAnalytics(): AdminAnalyticsState {
  const [cash, setCash] = useState<CashPosition | null>(null);
  const [cashStatus, setCashStatus] = useState<Status>('loading');
  const [revenue, setRevenue] = useState<Revenue | null>(null);
  const [economics, setEconomics] = useState<RiderEconomics | null>(null);
  const [periodStatus, setPeriodStatus] = useState<Status>('loading');
  const [period, setPeriod] = useState<KpiPeriod>(DEFAULT_PERIOD);
  const [failure, setFailure] = useState<AnalyticsFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  /** Bumped per period load, so a slow answer for an older period cannot land. */
  const generation = useRef(0);

  useEffect(() => {
    let cancelled = false;
    setCashStatus('loading');
    adminAnalyticsRepository
      .cashPosition()
      .then((position) => {
        if (cancelled) return;
        setCash(position);
        setCashStatus('ready');
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        setFailure(error instanceof AnalyticsError ? error.code : 'failed');
        setCashStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    setPeriodStatus('loading');
    Promise.all([adminAnalyticsRepository.revenue(period), adminAnalyticsRepository.riderEconomics(period)])
      .then(([nextRevenue, nextEconomics]) => {
        if (id !== generation.current) return;
        setRevenue(nextRevenue);
        setEconomics(nextEconomics);
        setPeriodStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        setFailure(error instanceof AnalyticsError ? error.code : 'failed');
        setPeriodStatus('error');
      });
  }, [period, reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return {
    cashStatus,
    cash,
    periodStatus,
    revenue,
    economics,
    period,
    failure,
    setPeriod,
    reload,
  };
}
