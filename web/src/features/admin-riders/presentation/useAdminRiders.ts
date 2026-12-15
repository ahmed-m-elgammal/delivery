'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { failureFromUnknown, type MoneyFailure } from '../../admin-money/domain/money-error';
import { ridersRepository } from '../data';
import {
  countRiders,
  filterRiders,
  stoppedRiderFor,
  type AdminRider,
  type RiderDecision,
  type RiderFilter,
  type RiderVendorOption,
} from '../domain/riders';

export interface AdminRidersState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while the queue is on screen: the rows stay and say so. */
  stale: boolean;
  visible: AdminRider[];
  vendors: RiderVendorOption[];
  counts: Record<RiderFilter, number>;
  /** Every rider's cash for Marketak, added up: a total, never the filter's. */
  holding: number;
  filter: RiderFilter;
  query: string;
  /** The rider being changed right now; one change at a time. */
  busyId: string | null;
  /** True while a new rider is being created. */
  creating: boolean;
  error: MoneyFailure | null;
  setFilter: (filter: RiderFilter) => void;
  setQuery: (query: string) => void;
  decide: (userId: string, decision: RiderDecision, generation: string | null) => Promise<void>;
  link: (userId: string, vendorId: string | null) => Promise<void>;
  create: (email: string, vendorId: string | null) => Promise<boolean>;
  /** The stopped rider that email belongs to, if any: Add Rider would lift their
   * refusal or their revoke, so the form says so before the click. */
  stoppedFor: (email: string) => AdminRider | null;
  reload: () => void;
}

/** All riders-screen logic. A change shows only after the server accepted it and the list was read again. */
export function useAdminRiders(): AdminRidersState {
  const [riders, setRiders] = useState<AdminRider[]>([]);
  const [vendors, setVendors] = useState<RiderVendorOption[]>([]);
  const [status, setStatus] = useState<AdminRidersState['status']>('loading');
  const [filter, setFilter] = useState<RiderFilter>('all');
  const [query, setQuery] = useState('');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);
  const [error, setError] = useState<MoneyFailure | null>(null);
  const [stale, setStale] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);
  /** Whether the queue holds rows, so a failed refresh keeps them instead of blanking. */
  const listShown = useRef(false);
  listShown.current = riders.length > 0;

  useEffect(() => {
    let cancelled = false;
    if (!listShown.current) setStatus('loading');
    Promise.all([ridersRepository.list(), ridersRepository.vendors()])
      .then(([list, vendorOptions]) => {
        if (cancelled) return;
        setRiders(list);
        setVendors(vendorOptions);
        setStatus('ready');
        setStale(false);
      })
      .catch(() => {
        if (cancelled) return;
        const next = afterFailure(listShown.current, 'failed');
        setStatus(next.status);
        setStale(next.stale);
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const run = useCallback(async (id: string | null, action: () => Promise<void>): Promise<boolean> => {
    setError(null);
    try {
      await action();
      setRiders(await ridersRepository.list());
      return true;
    } catch (caught) {
      const failure = failureFromUnknown(caught);
      setError(failure);
      // The queue moved under this click: the request was cancelled, asked
      // again, or decided somewhere else. Read it again so the screen shows the
      // rows as they really are instead of the list the click was made on.
      if (failure === 'requestChanged') {
        try {
          setRiders(await ridersRepository.list());
        } catch {
          // the failure already says what happened
        }
      }
      return false;
    }
  }, []);

  const guarded = useCallback(
    async (id: string, action: () => Promise<void>) => {
      if (busyId || creating) return;
      setBusyId(id);
      await run(id, action);
      setBusyId(null);
    },
    [busyId, creating, run],
  );

  const create = useCallback(
    async (email: string, vendorId: string | null) => {
      if (busyId || creating) return false;
      setCreating(true);
      const ok = await run(null, () => ridersRepository.create(email, vendorId));
      setCreating(false);
      return ok;
    },
    [busyId, creating, run],
  );

  return {
    status,
    stale,
    visible: useMemo(() => filterRiders(riders, filter, query), [riders, filter, query]),
    vendors,
    counts: useMemo(() => countRiders(riders), [riders]),
    holding: useMemo(
      () => riders.reduce((total, rider) => total + Math.max(0, rider.owesPiasters), 0),
      [riders],
    ),
    filter,
    query,
    busyId,
    creating,
    error,
    setFilter,
    setQuery,
    decide: async (userId, decision, generation) => {
      // No token, no decision: a row that arrived without its generation is one
      // this screen cannot safely act on, so the queue is read again instead.
      if (!generation) {
        setError('requestChanged');
        try {
          setRiders(await ridersRepository.list());
        } catch {
          // the failure already says what happened
        }
        return;
      }
      await guarded(userId, () => ridersRepository.decide(userId, decision, generation));
    },
    link: (userId, vendorId) => guarded(userId, () => ridersRepository.link(userId, vendorId)),
    create,
    stoppedFor: (email) => stoppedRiderFor(riders, email),
    reload,
  };
}
