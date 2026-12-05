'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { adminOpsRepository } from '../data';
import { OpsError, DEFAULT_PERIOD, type KpiPeriod, type OpsFailure } from '../domain/ops';
import type { DispatchGaps } from '../domain/dispatch';

type Status = 'loading' | 'error' | 'ready';

export interface AdminDispatchState {
  status: Status;
  gaps: DispatchGaps | null;
  period: KpiPeriod;
  failure: OpsFailure | null;
  setPeriod: (period: KpiPeriod) => void;
  /** A refresh failed while the figures are on screen: they stay and say they may be old. */
  stale: boolean;
  reload: () => void;
}

/** Demand by weekday and hour, and the parts still waiting for a rider. */
export function useAdminDispatch(): AdminDispatchState {
  const [gaps, setGaps] = useState<DispatchGaps | null>(null);
  const [status, setStatus] = useState<Status>('loading');
  const [stale, setStale] = useState(false);
  const [period, setPeriod] = useState<KpiPeriod>(DEFAULT_PERIOD);
  const [failure, setFailure] = useState<OpsFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const generation = useRef(0);

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    if (gaps === null) setStatus('loading');
    adminOpsRepository
      .dispatchGaps(period)
      .then((next) => {
        if (id !== generation.current) return;
        setGaps(next);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        const code = error instanceof OpsError ? error.code : 'failed';
        setFailure(code);
        const next = afterFailure(gaps !== null, code === 'notAllowed' ? 'notAllowed' : 'failed');
        setStatus(next.status as Status);
        setStale(next.stale);
      });
  }, [period, reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return { status, gaps, period, failure, stale, setPeriod, reload };
}
