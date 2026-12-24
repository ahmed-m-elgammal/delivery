'use client';

import { useCallback, useEffect, useRef } from 'react';

interface AlertChimeOptions {
  /** True while at least one order is waiting to be accepted. */
  active: boolean;
  /** Sound only plays after the vendor enables it with a tap (browser rule). */
  enabled: boolean;
  repeatMs: number;
  /**
   * The id of a notification that just arrived (0280). One chime for it, even
   * when nothing is waiting for an accept: a part with nothing to prepare is
   * accepted at placement, so `active` alone would stay silent for a market
   * order that the shop still has to pack.
   */
  arrival?: string | null;
}

/**
 * Two-tone chime for unaccepted orders. Browsers block audio until a user
 * gesture, so `unlock` runs inside the toggle's click. Repeats on the
 * vendor_alert_repeat_min setting until the order is accepted.
 */
export function useAlertChime({ active, enabled, repeatMs, arrival = null }: AlertChimeOptions) {
  const contextRef = useRef<AudioContext | null>(null);

  const play = useCallback(() => {
    const context = contextRef.current;
    if (!context || context.state !== 'running') return;
    const now = context.currentTime;
    [0, 0.22].forEach((offset, index) => {
      const oscillator = context.createOscillator();
      const gain = context.createGain();
      oscillator.type = 'sine';
      oscillator.frequency.value = index === 0 ? 880 : 1180;
      gain.gain.setValueAtTime(0.0001, now + offset);
      gain.gain.exponentialRampToValueAtTime(0.22, now + offset + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, now + offset + 0.18);
      oscillator.connect(gain).connect(context.destination);
      oscillator.start(now + offset);
      oscillator.stop(now + offset + 0.2);
    });
  }, []);

  const unlock = useCallback(() => {
    const AudioContextClass =
      window.AudioContext ??
      (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!AudioContextClass) return;
    if (!contextRef.current) contextRef.current = new AudioContextClass();
    void contextRef.current.resume();
  }, []);

  useEffect(() => {
    if (!enabled || !active) return;
    play();
    const id = window.setInterval(play, repeatMs);
    return () => window.clearInterval(id);
  }, [active, enabled, play, repeatMs]);

  // One chime per arrival. The first value is the state the screen opened in, so
  // a refresh does not ring for orders that came in before the shop looked.
  const lastArrival = useRef<string | null>(arrival);
  useEffect(() => {
    if (!arrival || arrival === lastArrival.current) return;
    lastArrival.current = arrival;
    // a waiting order already rings through the loop above; this is for the
    // arrivals that never make it into that state
    if (enabled && !active) play();
  }, [arrival, active, enabled, play]);

  return { unlock };
}
