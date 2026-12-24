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
import { readShopOwnerLogin, resetShopOwnerPassword, type ResetOutcome } from './reset-flow';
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
  type VendorTypeOption,
} from '../domain/vendors';


export type { CreateOutcome, VendorLoginInput } from './create-flow';
export type { ResetOutcome } from './reset-flow';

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
  /**
   * Sets a new password on the shop's owner login, for the shops that cannot
   * receive a reset mail. The password is passed straight through and kept
   * nowhere: the screen shows it once and that is the only copy.
   */
  resetOwnerPassword: (vendorId: string, password: string) => Promise<ResetOutcome>;
  /** The login the reset would change, read before the button: address only. */
  ownerLogin: (vendorId: string) => Promise<ResetOutcome>;
  setVendorStatus: (vendorId: string, status: VendorStatus) => Promise<void>;
  /**
   * The edit screen's save. null when it saved; the failure the database
   * answered otherwise, so the sheet shows the real sentence rather than the
   * generic one.
   */
  editVendor: (vendorId: string, edit: VendorEdit) => Promise<VendorFailure | null>;
  /** The types the picker offers, read from vendor_types with the list. */
  types: VendorTypeOption[];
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
  const [types, setTypes] = useState<VendorTypeOption[]>([]);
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
    // the types come with the list, so the edit sheet can open on a filled
    // picker instead of fetching its own list while the admin waits
    adminVendorsRepository
      .types()
      .then((rows) => {
        if (!cancelled) setTypes(rows);
      })
      .catch(() => {
        // a failed type read is not a failed vendor list: the picker falls back
        // to the shop's own code and the database still checks the choice
      });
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

  const resetOwnerPassword = useCallback(
    async (vendorId: string, password: string): Promise<ResetOutcome> => {
      if (inFlight.current) return { stage: 'failed', failure: 'failed' };
      inFlight.current = true;
      setWorking(true);
      setFailure(null);
      try {
        return await resetShopOwnerPassword(adminVendorsRepository, vendorId, password);
      } finally {
        inFlight.current = false;
        setWorking(false);
      }
    },
    [],
  );

  const ownerLogin = useCallback(
    (vendorId: string) => readShopOwnerLogin(adminVendorsRepository, vendorId),
    [],
  );

  const setVendorStatus = useCallback(
    async (vendorId: string, next: VendorStatus) => {
      await run(() => adminVendorsRepository.setStatus(vendorId, next));
    },
    [run],
  );
  /**
   * The edit, answering with its own failure rather than leaving it on the
   * state: the sheet that asked is the thing that has to word it, and reading
   * `failure` from the closure it captured would show the previous action's.
   */
  const editVendor = useCallback(async (vendorId: string, edit: VendorEdit) => {
    setWorking(true);
    setFailure(null);
    try {
      await adminVendorsRepository.edit(vendorId, edit);
      setReloadKey((key) => key + 1);
      return null;
    } catch (error) {
      const code = error instanceof VendorsError ? error.code : 'failed';
      setFailure(code);
      return code;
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
    failure, working, create, createLogin, resetOwnerPassword, ownerLogin, setVendorStatus, editVendor,
    types,
    assignOwner };
}
