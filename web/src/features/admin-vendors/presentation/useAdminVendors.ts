'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { afterFailure, isNotAllowed } from '@/components/ui/stale-state';
import { adminVendorsRepository } from '../data';
import {
  createShopAndLogin,
  linkLogin,
  type CreateOutcome,
  type VendorLoginInput,
} from './create-flow';
import {
  countByStatus,
  filterVendors,
  VendorsError,
  type AdminVendor,
  type NewVendor,
  type StatusFilter,
  type VendorEdit,
  type VendorFailure,
  type VendorStatus,
} from '../domain/vendors';
import { RemovalError, type RemovalFailure, type RemovalOutcome } from '../domain/vendor-removal';

export type { CreateOutcome, VendorLoginInput } from './create-flow';

/** What the removal sheet shows: the shop is gone, or why it is not. */
export type RemovalResult =
  | { outcome: RemovalOutcome }
  | { failure: RemovalFailure };

export interface AdminVendorsState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while the vendor list is on screen. */
  stale: boolean;
  /** Every vendor the list holds, before the filter. */
  vendors: AdminVendor[];
  /** Vendors after the filter, in display order. */
  visible: AdminVendor[];
  counts: Record<StatusFilter, number>;
  statusFilter: StatusFilter;
  query: string;
  setStatusFilter: (status: StatusFilter) => void;
  setQuery: (query: string) => void;
  reload: () => void;
  /** The last action's failure, or null. The add form reports its own. */
  failure: VendorFailure | null;
  working: boolean;
  /** Adds the shop and makes its login, in that order. */
  create: (vendor: NewVendor, login: VendorLoginInput) => Promise<CreateOutcome>;
  /** Makes the login for a shop that has none: the retry, and the manage sheet. */
  createLogin: (vendorId: string, login: VendorLoginInput) => Promise<CreateOutcome>;
  setVendorStatus: (vendorId: string, status: VendorStatus) => Promise<void>;
  /** The edit screen's save. false when the database refused it. */
  editVendor: (vendorId: string, edit: VendorEdit) => Promise<boolean>;
  /**
   * The removal, as the sheet reports it: the outcome when the shop is gone, or
   * the refusal the sheet words.
   */
  removeVendor: (vendorId: string) => Promise<RemovalResult>;
  assignOwner: (vendorId: string, email: string) => Promise<boolean>;
}

/** All vendors-list logic; the view renders it. */
export function useAdminVendors(): AdminVendorsState {
  const [vendors, setVendors] = useState<AdminVendor[]>([]);
  const [status, setStatus] = useState<AdminVendorsState['status']>('loading');
  const [statusFilter, setStatusFilter] = useState<StatusFilter>('all');
  const [query, setQuery] = useState('');
  const [reloadKey, setReloadKey] = useState(0);
  const [failure, setFailure] = useState<VendorFailure | null>(null);
  const [stale, setStale] = useState(false);
  const listShown = useRef(false);
  listShown.current = vendors.length > 0;
  const [working, setWorking] = useState(false);
  // one call at a time: a double tap on Add must not add the shop twice
  const inFlight = useRef(false);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    if (!listShown.current) setStatus('loading');
    adminVendorsRepository
      .list()
      .then((rows) => {
        if (cancelled) return;
        setVendors(rows);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        const next = afterFailure(listShown.current, isNotAllowed(error) ? 'notAllowed' : 'failed');
        setStatus(next.status);
        setStale(next.stale);
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  /** Run one write, then reload the list so the screen shows what the database holds. */
  const run = useCallback(async (action: () => Promise<unknown>): Promise<boolean> => {
    setWorking(true);
    setFailure(null);
    try {
      await action();
      setReloadKey((key) => key + 1);
      return true;
    } catch (error) {
      setFailure(error instanceof VendorsError ? error.code : 'failed');
      return false;
    } finally {
      setWorking(false);
    }
  }, []);

  const create = useCallback(
    async (vendor: NewVendor, login: VendorLoginInput): Promise<CreateOutcome> => {
      if (inFlight.current) return { stage: 'vendor', failure: 'failed' };
      inFlight.current = true;
      setWorking(true);
      setFailure(null);
      try {
        // The shop is reported to the list the moment it exists, inside the
        // flow, so the reload does not depend on the login going well.
        return await createShopAndLogin(adminVendorsRepository, vendor, login, () =>
          setReloadKey((key) => key + 1));
      } finally {
        inFlight.current = false;
        setWorking(false);
      }
    },
    [],
  );

  const createLogin = useCallback(
    async (vendorId: string, login: VendorLoginInput): Promise<CreateOutcome> => {
      if (inFlight.current) {
        return { stage: 'login', vendorId, failure: 'failed', keptEmail: null };
      }
      inFlight.current = true;
      setWorking(true);
      setFailure(null);
      try {
        const outcome = await linkLogin(adminVendorsRepository, vendorId, login);
        if (outcome.stage === 'done') setReloadKey((key) => key + 1);
        return outcome;
      } finally {
        inFlight.current = false;
        setWorking(false);
      }
    },
    [],
  );

  const setVendorStatus = useCallback(
    async (vendorId: string, next: VendorStatus) => {
      await run(() => adminVendorsRepository.setStatus(vendorId, next));
    },
    [run],
  );
  const editVendor = useCallback(
    (vendorId: string, edit: VendorEdit) => run(() => adminVendorsRepository.edit(vendorId, edit)),
    [run],
  );
  const removeVendor = useCallback(async (vendorId: string): Promise<RemovalResult> => {
    setWorking(true);
    setFailure(null);
    try {
      const outcome = await adminVendorsRepository.remove(vendorId);
      setReloadKey((key) => key + 1);
      return { outcome };
    } catch (error) {
      return { failure: error instanceof RemovalError ? error.code : 'failed' };
    } finally {
      setWorking(false);
    }
  }, []);
  const assignOwner = useCallback(
    (vendorId: string, email: string) => run(() => adminVendorsRepository.assignOwner(vendorId, email)),
    [run],
  );

  const visible = useMemo(
    () => filterVendors(vendors, { status: statusFilter, query }),
    [vendors, statusFilter, query],
  );
  const counts = useMemo(() => countByStatus(vendors), [vendors]);

  return { status, stale, vendors, visible, counts, statusFilter, query, setStatusFilter, setQuery, reload,
    failure, working, create, createLogin, setVendorStatus, editVendor, removeVendor, assignOwner };
}
