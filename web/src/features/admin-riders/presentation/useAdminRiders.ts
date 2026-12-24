'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { failureFromUnknown, type MoneyFailure } from '../../admin-money/domain/money-error';
import { settlementsRepository } from '../../admin-settlements/data';
import { totalOutstanding, type SettlementAccount } from '../../admin-settlements/domain/settlements';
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
import { applyCashBalances } from './plain-riders';

export interface AdminRidersState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while the queue is on screen: the rows stay and say so. */
  stale: boolean;
  visible: AdminRider[];
  vendors: RiderVendorOption[];
  counts: Record<RiderFilter, number>;
  /** Every rider's cash for Marketak, added up: a total, never the filter's.
   *  Read from the settlement accounts, the same rows the cash screen settles,
   *  so the two screens cannot show two totals for the same money. */
  holding: number;
  /** Those same accounts, for the ranked list of who owes: the rows the total
   *  above them is made of, including an account with no rider row. */
  cashAccounts: SettlementAccount[];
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

/**
 * A rider named by a link: the audit trail can only name a rider by the id it
 * recorded, so the riders screen reads `q` back out of the address bar and
 * starts with that rider in view (components/ui/admin-links).
 */
function riderQueryFromUrl(): string {
  if (typeof window === 'undefined') return '';
  return (new URLSearchParams(window.location.search).get('q') ?? '').trim();
}

/** All riders-screen logic. A change shows only after the server accepted it and the list was read again. */
export function useAdminRiders(): AdminRidersState {
  const [riders, setRiders] = useState<AdminRider[]>([]);
  const [cashAccounts, setCashAccounts] = useState<SettlementAccount[]>([]);
  const [vendors, setVendors] = useState<RiderVendorOption[]>([]);
  const [status, setStatus] = useState<AdminRidersState['status']>('loading');
  const [filter, setFilter] = useState<RiderFilter>('all');
  const [query, setQuery] = useState(riderQueryFromUrl);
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
    // The cash read rides along with the queue: the money on this screen has one
    // source, and a screen that cannot read it must say so rather than print a
    // second total of its own.
    Promise.all([ridersRepository.list(), ridersRepository.vendors(), settlementsRepository.accounts('rider')])
      .then(([list, vendorOptions, accounts]) => {
        if (cancelled) return;
        setRiders(list);
        setVendors(vendorOptions);
        setCashAccounts(accounts);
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

  // Each row's cash is the settlement account's figure, so a row and the total
  // above it, and this screen and the cash screen, all say the same thing.
  const withCash = useMemo(() => applyCashBalances(riders, cashAccounts), [riders, cashAccounts]);

  return {
    status,
    stale,
    visible: useMemo(() => filterRiders(withCash, filter, query), [withCash, filter, query]),
    vendors,
    counts: useMemo(() => countRiders(riders), [riders]),
    holding: useMemo(() => totalOutstanding(cashAccounts), [cashAccounts]),
    cashAccounts,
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
