'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { authRepository } from '@/features/auth/data/auth-repository';
import { readSoundPreference, writeSoundPreference } from '@/features/orders/presentation/sound-preference';
import type { VendorIdentity } from '../domain/vendor-session';
import { useVendorIdentity } from './VendorSessionProvider';

export interface VendorSessionState {
  /** Null on admin screens, where the signed-in person has no vendor. */
  vendor: VendorIdentity | null;
  soundEnabled: boolean;
  toggleSound: (unlock: () => void) => void;
  signOut: () => void;
}

/**
 * Vendor header state: who is signed in and whether the alert sound is on.
 * "Am I taking orders" lives in the branch store, which the shell, the hours
 * screen and the board all read.
 *
 * The sound choice is remembered: a vendor who turned the ring on yesterday
 * expects it to ring today. `unlock` runs inside the toggle's tap, because a
 * browser only allows audio after a gesture.
 */
export function useVendorSession(): VendorSessionState {
  const { vendor } = useVendorIdentity();
  const [soundEnabled, setSoundEnabled] = useState(false);
  const soundRef = useRef(false);

  useEffect(() => {
    const remembered = readSoundPreference();
    soundRef.current = remembered;
    setSoundEnabled(remembered);
  }, []);

  const applySound = useCallback((next: boolean) => {
    soundRef.current = next;
    setSoundEnabled(next);
    writeSoundPreference(next);
  }, []);

  const toggleSound = useCallback(
    (unlock: () => void) => {
      const next = !soundRef.current;
      if (next) unlock();
      applySound(next);
    },
    [applySound],
  );

  const signOut = useCallback(() => {
    void authRepository
      .signOut()
      .catch(() => {})
      .finally(() => {
        window.location.href = '/login/';
      });
  }, []);

  return { vendor, soundEnabled, toggleSound, signOut };
}
