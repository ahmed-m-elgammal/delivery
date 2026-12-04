'use client';

import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { loadVendorIdentity } from '../data/vendor-session-repository';
import { demoVendor, type VendorIdentity, type VendorSessionStatus } from '../domain/vendor-session';

export interface VendorIdentityValue {
  vendor: VendorIdentity | null;
  status: VendorSessionStatus;
  reload: () => void;
}

const Context = createContext<VendorIdentityValue | null>(null);

/** One read of the vendor identity for the whole dashboard. A demo build uses the fixture vendor. */
export function VendorSessionProvider({ children }: { children: ReactNode }) {
  const [vendor, setVendor] = useState<VendorIdentity | null>(supabaseClient ? null : demoVendor);
  const [status, setStatus] = useState<VendorSessionStatus>(supabaseClient ? 'loading' : 'ready');
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    if (!supabaseClient) return undefined;
    let cancelled = false;
    setStatus('loading');
    loadVendorIdentity(supabaseClient)
      .then((found) => {
        if (cancelled) return;
        setVendor(found);
        setStatus(found ? 'ready' : 'no-branch');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [attempt]);

  const reload = useCallback(() => setAttempt((n) => n + 1), []);
  const value = useMemo(() => ({ vendor, status, reload }), [vendor, status, reload]);
  return <Context.Provider value={value}>{children}</Context.Provider>;
}

export function useVendorIdentity(): VendorIdentityValue {
  const value = useContext(Context);
  if (!value) throw new Error('useVendorIdentity must be used inside VendorSessionProvider');
  return value;
}
