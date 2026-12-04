'use client';

import { useCallback, useEffect, useState } from 'react';
import { adminOverviewRepository } from '../data/mock-overview-repository';
import type { AdminOverview } from '../domain/overview';

export type AdminOverviewState =
  | { status: 'loading' }
  | { status: 'error'; reload: () => void }
  | { status: 'ready'; overview: AdminOverview; reload: () => void };

/** Reads the overview once when the screen opens and again on request. */
export function useAdminOverview(): AdminOverviewState {
  const [state, setState] = useState<AdminOverviewState>({ status: 'loading' });
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    setState({ status: 'loading' });
    adminOverviewRepository
      .load()
      .then((overview) => {
        if (!cancelled) setState({ status: 'ready', overview, reload });
      })
      .catch(() => {
        if (!cancelled) setState({ status: 'error', reload });
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey, reload]);

  return state;
}
