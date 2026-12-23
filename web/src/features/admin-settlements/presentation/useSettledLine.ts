'use client';

import { useCallback, useEffect, useRef, useState } from 'react';

/** A line that says what just happened, and takes itself down again.
 *
 *  The shift settlement needs this because the row stops carrying the shift the
 *  moment it is settled: without a line that outlives the row, the admin sees
 *  the figures vanish and nothing that says why. It is a small hook of its own
 *  so the settlements hook stays inside the file cap, and so a second screen
 *  that needs the same "it happened, then it went" line can use it.
 */
export function useSettledLine<T>(visibleMs: number) {
  const [value, setValue] = useState<T | null>(null);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const stop = useCallback(() => {
    if (timer.current !== null) {
      clearTimeout(timer.current);
      timer.current = null;
    }
  }, []);

  const show = useCallback(
    (next: T | null) => {
      stop();
      setValue(next);
      if (next === null) return;
      timer.current = setTimeout(() => {
        timer.current = null;
        setValue(null);
      }, visibleMs);
    },
    [stop, visibleMs],
  );

  useEffect(() => stop, [stop]);

  return [value, show] as const;
}
