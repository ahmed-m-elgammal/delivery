'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import {
  AnalyticsError,
  type AnalyticsFailure,
  type KpiPeriod,
} from '../../admin-analytics/domain/analytics';
import { adminGrowthRepository } from '../data';
import type { CustomerTrend, PromoEffect, VendorMargin } from '../domain/growth';

type Status = 'loading' | 'error' | 'ready';

const DEFAULT_GROWTH_PERIOD: KpiPeriod = '30d';

export interface AdminGrowthState {
  status: Status;
  promo: PromoEffect | null;
  margin: VendorMargin | null;
  trend: CustomerTrend | null;
  period: KpiPeriod;
  failure: AnalyticsFailure | null;
  setPeriod: (period: KpiPeriod) => void;
  reload: () => void;
}

/** All growth logic; the cards only render this state. */
export function useAdminGrowth(): AdminGrowthState {
  const [promo, setPromo] = useState<PromoEffect | null>(null);
  const [margin, setMargin] = useState<VendorMargin | null>(null);
  const [trend, setTrend] = useState<CustomerTrend | null>(null);
  const [status, setStatus] = useState<Status>('loading');
  const [period, setPeriod] = useState<KpiPeriod>(DEFAULT_GROWTH_PERIOD);
  const [failure, setFailure] = useState<AnalyticsFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const generation = useRef(0);

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    setStatus('loading');
    Promise.all([
      adminGrowthRepository.promoEffect(period),
      adminGrowthRepository.vendorMargin(period),
      adminGrowthRepository.customerTrend(period),
    ])
      .then(([nextPromo, nextMargin, nextTrend]) => {
        if (id !== generation.current) return;
        setPromo(nextPromo);
        setMargin(nextMargin);
        setTrend(nextTrend);
        setStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        setFailure(error instanceof AnalyticsError ? error.code : 'failed');
        setStatus('error');
      });
  }, [period, reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return { status, promo, margin, trend, period, failure, setPeriod, reload };
}
