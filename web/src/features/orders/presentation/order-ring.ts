/**
 * The new-order ring, as plain logic: no React, no Web Audio, no DOM. The
 * board's hook owns the browser side (`useOrderRing`), the tone lives in
 * `ringtone.ts`, and every rule below is testable with fake timers.
 *
 * Ali asked for the board to sound like a ringing phone, not a polite beep
 * (Telegram 61829908). The rules that make a ring useful instead of noise:
 * - only an order that arrives while the board is open rings; the orders
 *   already on the screen at load never do;
 * - one ring at a time, however many orders land together;
 * - the ring stops the moment the order that set it off is accepted;
 * - it is bounded by the vendor alert window, so a forgotten tab goes quiet;
 * - a ring the browser refused is remembered as owed, never faked.
 */

/** One ring-ring and the pause after it: two bursts, then silence. */
export const RING_CYCLE_MS = 2600;

/** Used when the caller has no alert window to hand (the board always has one). */
export const RING_STRETCH_MS = 120_000;

export type RingPlayback = 'played' | 'blocked';

export interface RingSink {
  /** Play one ring cycle. 'blocked' means the browser refused to make a sound. */
  ring(): RingPlayback;
  /** Silence whatever is still sounding. */
  silence(): void;
}

export interface RingView {
  /** The ring is sounding right now. */
  ringing: boolean;
  /** A ring was attempted and the browser refused it: the board offers a tap. */
  blocked: boolean;
}

export interface OrderRingOptions {
  sink: RingSink;
  /** How long one ring may run: the vendor alert window, from the settings table. */
  stretchMs?: number;
  cycleMs?: number;
  /** Called only when the visible state changes. */
  onChange?: (view: RingView) => void;
}

interface OwedRing {
  ids: string[];
  /** The window the ring still has left, so a late tap does not ring all night. */
  until: number;
}

const IDLE: RingView = { ringing: false, blocked: false };

export class OrderRing {
  private readonly sink: RingSink;

  private readonly onChange: ((view: RingView) => void) | undefined;

  private readonly cycleMs: number;

  private stretchMs: number;

  /** The board's unaccepted part ids as of the last sync. */
  private waiting = new Set<string>();

  /** The first snapshot arms the ring: what is already there is not news. */
  private armed = false;

  private enabled = false;

  /** The ids that set the current ring off. */
  private ringingFor: string[] = [];

  private timer: ReturnType<typeof setTimeout> | null = null;

  private until = 0;

  private owed: OwedRing | null = null;

  private state: RingView = IDLE;

  constructor({ sink, stretchMs = RING_STRETCH_MS, cycleMs = RING_CYCLE_MS, onChange }: OrderRingOptions) {
    this.sink = sink;
    this.stretchMs = stretchMs;
    this.cycleMs = cycleMs;
    this.onChange = onChange;
  }

  /** The vendor alert window can arrive after mount, when the settings load. */
  setStretch(stretchMs: number): void {
    this.stretchMs = stretchMs > 0 ? stretchMs : RING_STRETCH_MS;
  }

  view(): RingView {
    return this.state;
  }

  /**
   * Every board update. The first call is the baseline; after that a part id
   * that was not there before is a new order.
   */
  sync(waitingIds: string[]): void {
    const next = new Set(waitingIds);
    if (!this.armed) {
      this.armed = true;
      this.waiting = next;
      return;
    }
    const arrivals = waitingIds.filter((id) => !this.waiting.has(id));
    this.waiting = next;

    if (next.size === 0) {
      this.owed = null;
      this.stop();
      return;
    }
    // the order that set the ring off is accepted or gone: silence now, even
    // while older orders are still waiting (the ring stops on accept)
    if (this.ringingFor.length > 0 && !this.ringingFor.some((id) => next.has(id))) this.stop();
    // a blocked ring for an order that is no longer waiting is not owed any more
    if (this.owed && !this.owed.ids.some((id) => next.has(id))) this.stop();

    if (arrivals.length === 0 || !this.enabled) return;
    this.begin(arrivals, Date.now() + this.stretchMs);
  }

  /** The top bar's sound toggle. Turning it off silences at once. */
  setEnabled(enabled: boolean): void {
    if (this.enabled === enabled) return;
    this.enabled = enabled;
    if (!enabled) {
      this.stop();
      return;
    }
    // switched on by a tap: a ring the browser refused is still owed, as long
    // as its order is still waiting and its window has not closed
    const owed = this.owed;
    if (owed && Date.now() < owed.until && owed.ids.some((id) => this.waiting.has(id))) {
      this.begin(owed.ids, owed.until);
    }
  }

  /** Called after a gesture resumed the audio context. Plays an owed ring. */
  unlocked(): void {
    const owed = this.owed;
    if (!owed) return;
    if (Date.now() >= owed.until || !owed.ids.some((id) => this.waiting.has(id))) {
      this.stop();
      return;
    }
    this.begin(owed.ids, owed.until);
  }

  dispose(): void {
    this.owed = null;
    this.ringingFor = [];
    this.stop();
  }

  private begin(ids: string[], until: number): void {
    if (this.timer !== null) {
      // already ringing: a second order does not start a second ring, it just
      // keeps this one going while it is still unaccepted
      this.until = Math.max(this.until, until);
      return;
    }
    this.ringingFor = ids;
    this.owed = null;
    this.until = until;
    this.cycle(ids);
  }

  private cycle(ids: string[]): void {
    this.timer = null;
    if (Date.now() >= this.until) {
      this.stop();
      return;
    }
    if (this.sink.ring() === 'blocked') {
      // never pretend it rang: the board shows the tap that will let it
      this.owed = { ids, until: this.until };
      this.emit({ ringing: false, blocked: true });
      return;
    }
    this.emit({ ringing: true, blocked: false });
    const left = this.until - Date.now();
    this.timer = setTimeout(() => this.cycle(ids), Math.max(0, Math.min(this.cycleMs, left)));
  }

  private stop(): void {
    if (this.timer !== null) {
      clearTimeout(this.timer);
      this.timer = null;
    }
    this.sink.silence();
    this.until = 0;
    this.ringingFor = [];
    this.owed = null;
    this.emit(IDLE);
  }

  private emit(next: RingView): void {
    if (next.ringing === this.state.ringing && next.blocked === this.state.blocked) return;
    this.state = next;
    this.onChange?.(next);
  }
}
