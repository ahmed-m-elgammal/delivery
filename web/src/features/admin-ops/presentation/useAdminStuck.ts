'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { adminOpsRepository } from '../data';
import { OpsError, type OpsFailure } from '../domain/ops';
import type { StuckOrders } from '../domain/dispatch';

type Status = 'loading' | 'error' | 'ready';

export interface AdminStuckState {
  status: Status;
  stuck: StuckOrders | null;
  failure: OpsFailure | null;
  /** A refresh failed while rows are on screen: the rows stay and say they may be old. */
  stale: boolean;
  reload: () => void;
}

/** The parts stuck past their step's limit right now. A position, not a window. */
export function useAdminStuck(): AdminStuckState {
  const [stuck, setStuck] = useState<StuckOrders | null>(null);
  const [status, setStatus] = useState<Status>('loading');
  const [stale, setStale] = useState(false);
  const [failure, setFailure] = useState<OpsFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const generation = useRef(0);

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    if ((stuck?.rows.length ?? 0) === 0) setStatus('loading');
    adminOpsRepository
      .stuckOrders()
      .then((next) => {
        if (id !== generation.current) return;
        setStuck(next);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        const code = error instanceof OpsError ? error.code : 'failed';
        setFailure(code);
        const next = afterFailure((stuck?.rows.length ?? 0) > 0, code === 'notAllowed' ? 'notAllowed' : 'failed');
        setStatus(next.status as Status);
        setStale(next.stale);
      });
  }, [reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return { status, stuck, failure, stale, reload };
}
