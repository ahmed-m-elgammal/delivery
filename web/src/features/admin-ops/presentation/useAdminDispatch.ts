'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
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
  reload: () => void;
}

/** Demand by weekday and hour, and the parts still waiting for a rider. */
export function useAdminDispatch(): AdminDispatchState {
  const [gaps, setGaps] = useState<DispatchGaps | null>(null);
  const [status, setStatus] = useState<Status>('loading');
  const [period, setPeriod] = useState<KpiPeriod>(DEFAULT_PERIOD);
  const [failure, setFailure] = useState<OpsFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const generation = useRef(0);

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    setStatus('loading');
    adminOpsRepository
      .dispatchGaps(period)
      .then((next) => {
        if (id !== generation.current) return;
        setGaps(next);
        setStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        setFailure(error instanceof OpsError ? error.code : 'failed');
        setStatus('error');
      });
  }, [period, reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return { status, gaps, period, failure, setPeriod, reload };
}
