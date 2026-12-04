'use client';

import { useCallback, useEffect, useState } from 'react';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { insightsRepository } from '../data';
import { parseInsights, type Insights, type InsightsPeriod } from '../domain/insights';

export interface InsightsState {
  status: 'loading' | 'error' | 'ready';
  period: InsightsPeriod;
  setPeriod: (period: InsightsPeriod) => void;
  insights: Insights;
  reload: () => void;
}

/** Insights screen state: the signed-in vendor's own numbers for the chosen period. */
export function useInsights(): InsightsState {
  const { vendor } = useVendorSession();
  const vendorId = vendor?.id ?? null;
  const [period, setPeriod] = useState<InsightsPeriod>('7d');
  const [insights, setInsights] = useState<Insights>(() => parseInsights({}));
  const [status, setStatus] = useState<InsightsState['status']>('loading');
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    if (!vendorId) return undefined;
    let cancelled = false;
    setStatus('loading');
    insightsRepository
      .read(vendorId, period)
      .then((next) => {
        if (cancelled) return;
        setInsights(next);
        setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [vendorId, period, reloadKey]);

  return { status, period, setPeriod, insights, reload };
}
