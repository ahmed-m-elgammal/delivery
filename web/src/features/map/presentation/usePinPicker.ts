'use client';

import { useCallback, useState } from 'react';
import { isUsablePin, type GeoPoint } from '../domain/geo';

export type LocateFailure = 'denied' | 'unavailable';

export interface PinPickerState {
  pin: GeoPoint | null;
  locating: boolean;
  failure: LocateFailure | null;
  /** The map reports a tap or a drag; unusable points (NaN, 0/0) are ignored. */
  setPin: (point: GeoPoint) => void;
  clear: () => void;
  useMyLocation: () => void;
}

type Locator = (
  onFix: (point: GeoPoint) => void,
  onFail: (failure: LocateFailure) => void,
) => void;

const GEOLOCATION_TIMEOUT_MS = 10000;
const PERMISSION_DENIED = 1;

/** The browser's one-shot position, mapped onto the two failures the screen words. */
const browserLocator: Locator = (onFix, onFail) => {
  if (typeof navigator === 'undefined' || !navigator.geolocation) {
    onFail('unavailable');
    return;
  }
  navigator.geolocation.getCurrentPosition(
    (position) => onFix({ lat: position.coords.latitude, lon: position.coords.longitude }),
    (error) => onFail(error.code === PERMISSION_DENIED ? 'denied' : 'unavailable'),
    { enableHighAccuracy: true, timeout: GEOLOCATION_TIMEOUT_MS },
  );
};

/** State of the pin picker. The locator is injectable so tests need no browser. */
export function usePinPicker(initial: GeoPoint | null = null, locate: Locator = browserLocator): PinPickerState {
  const [pin, setPinState] = useState<GeoPoint | null>(isUsablePin(initial) ? initial : null);
  const [locating, setLocating] = useState(false);
  const [failure, setFailure] = useState<LocateFailure | null>(null);

  const setPin = useCallback((point: GeoPoint) => {
    if (!isUsablePin(point)) return;
    setFailure(null);
    setPinState(point);
  }, []);

  const clear = useCallback(() => {
    setFailure(null);
    setPinState(null);
  }, []);

  const useMyLocation = useCallback(() => {
    setLocating(true);
    setFailure(null);
    locate(
      (point) => {
        setLocating(false);
        if (isUsablePin(point)) setPinState(point);
        else setFailure('unavailable');
      },
      (why) => {
        setLocating(false);
        setFailure(why);
      },
    );
  }, [locate]);

  return { pin, locating, failure, setPin, clear, useMyLocation };
}
