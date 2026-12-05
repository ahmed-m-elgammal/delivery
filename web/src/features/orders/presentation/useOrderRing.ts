'use client';

import { useCallback, useEffect, useState } from 'react';
import { OrderRing, type RingView } from './order-ring';
import { createRingtone } from './ringtone';

interface UseOrderRingOptions {
  /**
   * Part ids of the orders still waiting to be accepted, in board order, or
   * null while the board has not loaded yet. Null matters: the first snapshot
   * is what the ring counts as "already there", so an empty board must not
   * arm it early or the orders on the screen at load would ring.
   */
  waitingIds: string[] | null;
  /** The vendor's sound toggle (شغل الصوت). */
  enabled: boolean;
  /** The vendor alert window: how long one ring may run, from the settings table. */
  stretchMs: number;
}

export interface OrderRingState extends RingView {
  /** Resume audio inside a tap: the top bar's sound toggle calls this. */
  unlock: () => void;
  /** The board's one-line "let the ring sound" affordance calls this. */
  enable: () => void;
}

/**
 * Wires the ring to the board: the ids that arrive, the sound toggle, and the
 * browser's rule that no audio plays before someone touches the page.
 */
export function useOrderRing({ waitingIds, enabled, stretchMs }: UseOrderRingOptions): OrderRingState {
  const [audio] = useState(createRingtone);
  const [view, setView] = useState<RingView>({ ringing: false, blocked: false });
  const [ring] = useState(() => new OrderRing({ sink: audio, onChange: setView }));

  // a string dependency, so the effect runs when the waiting set changes and
  // not on every render of the board
  const waitingKey = waitingIds === null ? null : waitingIds.join('|');

  useEffect(() => {
    ring.setStretch(stretchMs);
  }, [ring, stretchMs]);

  useEffect(() => {
    if (waitingKey === null) return;
    ring.sync(waitingKey === '' ? [] : waitingKey.split('|'));
  }, [ring, waitingKey]);

  useEffect(() => {
    ring.setEnabled(enabled);
  }, [ring, enabled]);

  const resume = useCallback(() => {
    void audio.unlock().then((running) => {
      if (running) ring.unlocked();
    });
  }, [audio, ring]);

  // With sound on, the first touch anywhere lets the next ring through. Before
  // that, the ring reports itself blocked and the board offers the same tap.
  useEffect(() => {
    if (!enabled) return undefined;
    const events: Array<keyof WindowEventMap> = ['pointerdown', 'keydown', 'touchstart'];
    for (const name of events) window.addEventListener(name, resume, { passive: true });
    return () => {
      for (const name of events) window.removeEventListener(name, resume);
    };
  }, [enabled, resume]);

  useEffect(() => () => ring.dispose(), [ring]);

  useEffect(() => () => audio.dispose(), [audio]);

  return { ...view, unlock: resume, enable: resume };
}
