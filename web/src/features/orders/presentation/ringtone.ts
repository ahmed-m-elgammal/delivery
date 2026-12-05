'use client';

import type { RingSink } from './order-ring';

/**
 * The sound of a telephone, synthesized with the Web Audio API: two sine
 * oscillators 40 Hz apart warble the way a ring tone does, and each cycle is
 * "ring-ring" followed by silence. No audio file ships with the dashboard and
 * no package is added for it.
 */
const RING_TONES_HZ = [440, 480];
/** Two bursts per cycle: the "ring-ring" of a phone, then the pause. */
const BURST_OFFSETS_S = [0, 0.62];
const BURST_S = 0.42;
/**
 * Per oscillator, and two oscillators sound at once, so the two add: 0.45 each
 * peaks at 0.9 of full scale (about -0.9 dBFS) where they line up, which is
 * loud enough to carry across a kitchen and still leaves headroom, because
 * anything above 0.5 each would clip at the destination and a clipped ring
 * buzzes instead of ringing.
 */
const PEAK_GAIN = 0.45;
const ATTACK_S = 0.03;
const RELEASE_S = 0.08;
const START_PAD_S = 0.02;

export interface Ringtone extends RingSink {
  /**
   * Resume audio inside a user gesture. Browsers keep an audio context
   * suspended until someone touches the page, so this is the only honest
   * moment to make the ring audible.
   */
  unlock: () => Promise<boolean>;
  dispose: () => void;
}

type AudioContextClass = typeof AudioContext;

function audioContextClass(): AudioContextClass | null {
  if (typeof window === 'undefined') return null;
  const browser = window as unknown as {
    AudioContext?: AudioContextClass;
    webkitAudioContext?: AudioContextClass;
  };
  return browser.AudioContext ?? browser.webkitAudioContext ?? null;
}

export function createRingtone(): Ringtone {
  let context: AudioContext | null = null;
  let sounding: OscillatorNode[] = [];

  const ensure = (): AudioContext | null => {
    if (context) return context;
    const ContextClass = audioContextClass();
    if (!ContextClass) return null;
    try {
      context = new ContextClass();
    } catch {
      context = null;
    }
    return context;
  };

  const silence = (): void => {
    for (const oscillator of sounding) {
      try {
        oscillator.stop();
      } catch {
        // already finished: nothing to stop
      }
    }
    sounding = [];
  };

  const unlock = async (): Promise<boolean> => {
    const audio = ensure();
    if (!audio) return false;
    if (audio.state === 'suspended') {
      try {
        await audio.resume();
      } catch {
        return false;
      }
    }
    return audio.state === 'running';
  };

  const ring = (): 'played' | 'blocked' => {
    const audio = ensure();
    if (!audio) return 'blocked';
    if (audio.state !== 'running') {
      // suspended until a gesture: report it instead of pretending it rang
      void audio.resume().catch(() => undefined);
      return 'blocked';
    }
    silence();
    const start = audio.currentTime + START_PAD_S;
    for (const offset of BURST_OFFSETS_S) {
      for (const frequency of RING_TONES_HZ) {
        const oscillator = audio.createOscillator();
        const gain = audio.createGain();
        const at = start + offset;
        oscillator.type = 'sine';
        oscillator.frequency.value = frequency;
        gain.gain.setValueAtTime(0.0001, at);
        gain.gain.exponentialRampToValueAtTime(PEAK_GAIN, at + ATTACK_S);
        gain.gain.setValueAtTime(PEAK_GAIN, at + BURST_S - RELEASE_S);
        gain.gain.exponentialRampToValueAtTime(0.0001, at + BURST_S);
        oscillator.connect(gain).connect(audio.destination);
        oscillator.start(at);
        oscillator.stop(at + BURST_S + 0.01);
        sounding.push(oscillator);
      }
    }
    return 'played';
  };

  const dispose = (): void => {
    silence();
    if (context) {
      void context.close().catch(() => undefined);
      context = null;
    }
  };

  return { ring, silence, unlock, dispose };
}
