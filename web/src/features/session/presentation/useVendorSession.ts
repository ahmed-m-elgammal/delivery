'use client';

import { useCallback, useState } from 'react';
import { demoVendor, type VendorIdentity } from '../domain/vendor-session';

export interface VendorSessionState {
  vendor: VendorIdentity;
  busy: boolean;
  soundEnabled: boolean;
  toggleBusy: () => void;
  toggleSound: (unlock: () => void) => void;
  signOut: () => void;
}

/**
 * Vendor header state: identity, the Busy switch (pause new orders) and the
 * alert sound switch. Busy will write the branch flag through the API; here it
 * flips local state so the review build shows both states.
 */
export function useVendorSession(): VendorSessionState {
  const [busy, setBusy] = useState(false);
  const [soundEnabled, setSoundEnabled] = useState(false);

  const toggleBusy = useCallback(() => setBusy((value) => !value), []);

  const toggleSound = useCallback(
    (unlock: () => void) => {
      setSoundEnabled((current) => {
        if (!current) unlock();
        return !current;
      });
    },
    [],
  );

  const signOut = useCallback(() => {
    window.location.href = '/login/';
  }, []);

  return { vendor: demoVendor, busy, soundEnabled, toggleBusy, toggleSound, signOut };
}
