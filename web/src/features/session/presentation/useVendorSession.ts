'use client';

import { useCallback, useState } from 'react';
import { authRepository } from '@/features/auth/data/auth-repository';
import { demoVendor, type VendorIdentity } from '../domain/vendor-session';

export interface VendorSessionState {
  vendor: VendorIdentity;
  soundEnabled: boolean;
  toggleSound: (unlock: () => void) => void;
  signOut: () => void;
}

/**
 * Vendor header state: who is signed in and whether the alert sound is on.
 * "Am I taking orders" lives in the branch store, which the shell, the hours
 * screen and the board all read.
 */
export function useVendorSession(): VendorSessionState {
  const [soundEnabled, setSoundEnabled] = useState(false);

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
    void authRepository
      .signOut()
      .catch(() => {})
      .finally(() => {
      window.location.href = '/login/';
    });
  }, []);

  return { vendor: demoVendor, soundEnabled, toggleSound, signOut };
}
