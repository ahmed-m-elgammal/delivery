'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { adminOpsRepository } from '../data';
import { OpsError, type OpsFailure } from '../domain/ops';
import type { StuckOrders } from '../domain/dispatch';

type Status = 'loading' | 'error' | 'ready';

export interface AdminStuckState {
  status: Status;
  stuck: StuckOrders | null;
  failure: OpsFailure | null;
  reload: () => void;
}

/** The parts stuck past their step's limit right now. A position, not a window. */
export function useAdminStuck(): AdminStuckState {
  const [stuck, setStuck] = useState<StuckOrders | null>(null);
  const [status, setStatus] = useState<Status>('loading');
  const [failure, setFailure] = useState<OpsFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const generation = useRef(0);

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    setStatus('loading');
    adminOpsRepository
      .stuckOrders()
      .then((next) => {
        if (id !== generation.current) return;
        setStuck(next);
        setStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        setFailure(error instanceof OpsError ? error.code : 'failed');
        setStatus('error');
      });
  }, [reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return { status, stuck, failure, reload };
}
