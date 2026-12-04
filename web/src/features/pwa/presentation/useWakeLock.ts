'use client';

import { useEffect, useState } from 'react';
import { createWakeLock, type WakeLockEnv } from '../domain/wake-lock';

function browserEnv(): WakeLockEnv {
  const nav = navigator as unknown as { wakeLock?: WakeLockEnv['wakeLock'] };
  return {
    wakeLock: nav.wakeLock,
    visibilityState: () => document.visibilityState,
    onVisibilityChange: (listener) => {
      document.addEventListener('visibilitychange', listener);
      return () => document.removeEventListener('visibilitychange', listener);
    },
  };
}

/** Holds the screen awake while `active` is true. Returns whether it is held now. */
export function useWakeLock(active: boolean): boolean {
  const [held, setHeld] = useState(false);
  useEffect(() => {
    if (!active) return undefined;
    const controller = createWakeLock(browserEnv(), setHeld);
    controller.start();
    return () => {
      void controller.stop();
    };
  }, [active]);
  return held;
}
