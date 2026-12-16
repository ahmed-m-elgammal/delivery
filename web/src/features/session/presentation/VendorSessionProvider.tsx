'use client';

import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { readStoredStoreId, setActingStoreId, writeStoredStoreId } from '../data/acting-store';
import { loadVendorStores } from '../data/vendor-session-repository';
import {
  actingStore,
  buildStoreIdentity,
  demoVendor,
  firstBranch,
  type VendorIdentity,
  type VendorSessionStatus,
  type VendorStore,
} from '../domain/vendor-session';

export interface VendorIdentityValue {
  vendor: VendorIdentity | null;
  /** Every store this login may act for. One means no choice is needed. */
  stores: VendorStore[];
  /** The store the dashboard is acting for, or null while it is being chosen. */
  storeId: string | null;
  chooseStore: (storeId: string) => void;
  status: VendorSessionStatus;
  reload: () => void;
}

const Context = createContext<VendorIdentityValue | null>(null);

/**
 * One read of the vendor identity for the whole dashboard, and the store it acts
 * for. A login that covers one store acts for it with no question, as it always
 * did. A login that covers more than one is asked once, and the answer is kept
 * for the next visit and validated against the memberships every time, so a
 * store the person has lost is never acted for. A demo build uses the fixture.
 */
export function VendorSessionProvider({ children }: { children: ReactNode }) {
  const [stores, setStores] = useState<VendorStore[]>([]);
  const [storeId, setStoreId] = useState<string | null>(null);
  const [vendor, setVendor] = useState<VendorIdentity | null>(supabaseClient ? null : demoVendor);
  const [status, setStatus] = useState<VendorSessionStatus>(supabaseClient ? 'loading' : 'ready');
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    if (!supabaseClient) return undefined;
    let cancelled = false;
    setStatus('loading');
    loadVendorStores(supabaseClient)
      .then((found) => {
        if (cancelled) return;
        const chosen = actingStore(found, readStoredStoreId());
        const store = found.find((entry) => entry.id === chosen) ?? null;
        const branch = store ? firstBranch(store) : null;
        // the gateways read this: every store-scoped call carries the store the
        // screens are showing, and the server checks it against their memberships
        setActingStoreId(chosen);
        if (chosen !== null) writeStoredStoreId(chosen);
        setStores(found);
        setStoreId(chosen);
        setVendor(store && branch ? buildStoreIdentity(store, branch) : null);
        if (found.length === 0 || (chosen !== null && !branch)) setStatus('no-branch');
        else if (chosen === null) setStatus('choosing');
        else setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [attempt]);

  const reload = useCallback(() => setAttempt((n) => n + 1), []);

  const chooseStore = useCallback(
    (next: string) => {
      // only a store this login is staff of, and only one that has a branch to show
      if (!stores.some((store) => store.id === next)) return;
      writeStoredStoreId(next);
      setActingStoreId(next);
      // re-read everything, so no screen keeps showing the other store's data
      setAttempt((n) => n + 1);
    },
    [stores],
  );

  const value = useMemo(
    () => ({ vendor, stores, storeId, chooseStore, status, reload }),
    [vendor, stores, storeId, chooseStore, status, reload],
  );
  return <Context.Provider value={value}>{children}</Context.Provider>;
}

export function useVendorIdentity(): VendorIdentityValue {
  const value = useContext(Context);
  if (!value) throw new Error('useVendorIdentity must be used inside VendorSessionProvider');
  return value;
}
