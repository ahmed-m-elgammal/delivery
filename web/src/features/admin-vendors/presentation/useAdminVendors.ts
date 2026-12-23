'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { afterFailure, isNotAllowed } from '@/components/ui/stale-state';
import { adminVendorsRepository } from '../data';
import { VendorLoginError, type VendorLogin, type VendorLoginFailure } from '../domain/vendor-login';
import {
  countByStatus,
  filterVendors,
  validateNewVendor,
  VendorsError,
  type AdminVendor,
  type NewVendor,
  type StatusFilter,
  type VendorFailure,
  type VendorStatus,
} from '../domain/vendors';

/** What the add-vendor form hands over with the shop: its login. */
export interface VendorLoginInput {
  /** Generated in the form and shown to the admin before he confirms. */
  password: string;
  /** An address the admin named instead: that login is linked, none is made. */
  existingEmail?: string;
}

/**
 * What adding a shop produced, stage by stage. The two steps are not one
 * transaction - the shop is the dashboard's own admin_create_vendor call and
 * the login is the edge function - so the form has to be able to say which half
 * happened: a shop with no login is a shop to try again, not a lost vendor.
 */
export type CreateOutcome =
  | { stage: 'done'; vendorId: string; login: VendorLogin }
  | { stage: 'vendor'; failure: VendorFailure }
  | { stage: 'login'; vendorId: string; failure: VendorLoginFailure };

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
  /** Tries the login again for a shop that was added without one. */
  retryLogin: (vendorId: string, login: VendorLoginInput) => Promise<CreateOutcome>;
  setVendorStatus: (vendorId: string, status: VendorStatus) => Promise<void>;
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

  /** The login half, on its own: the shop is already there when this runs. */
  const makeLogin = useCallback(
    async (vendorId: string, login: VendorLoginInput): Promise<CreateOutcome> => {
      try {
        const made = await adminVendorsRepository.createOwnerLogin(vendorId, login);
        setReloadKey((key) => key + 1);
        return { stage: 'done', vendorId, login: made };
      } catch (error) {
        const code = error instanceof VendorLoginError ? error.code : 'failed';
        return { stage: 'login', vendorId, failure: code };
      }
    },
    [],
  );

  const create = useCallback(
    async (vendor: NewVendor, login: VendorLoginInput): Promise<CreateOutcome> => {
      const invalid = validateNewVendor(vendor);
      if (invalid) return { stage: 'vendor', failure: invalid };
      if (inFlight.current) return { stage: 'vendor', failure: 'failed' };
      inFlight.current = true;
      setWorking(true);
      setFailure(null);
      try {
        let vendorId: string;
        try {
          vendorId = await adminVendorsRepository.create(vendor);
        } catch (error) {
          return {
            stage: 'vendor',
            failure: error instanceof VendorsError ? error.code : 'failed',
          };
        }
        return await makeLogin(vendorId, login);
      } finally {
        inFlight.current = false;
        setWorking(false);
      }
    },
    [makeLogin],
  );

  const retryLogin = useCallback(
    async (vendorId: string, login: VendorLoginInput): Promise<CreateOutcome> => {
      if (inFlight.current) return { stage: 'login', vendorId, failure: 'failed' };
      inFlight.current = true;
      setWorking(true);
      try {
        return await makeLogin(vendorId, login);
      } finally {
        inFlight.current = false;
        setWorking(false);
      }
    },
    [makeLogin],
  );

  const setVendorStatus = useCallback(
    async (vendorId: string, next: VendorStatus) => {
      await run(() => adminVendorsRepository.setStatus(vendorId, next));
    },
    [run],
  );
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
    failure, working, create, retryLogin, setVendorStatus, assignOwner };
}
