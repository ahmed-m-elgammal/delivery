// The pause switch, on the server (migration 0057). Until now the dashboard's
// pause was React state in one tab: a reload put the vendor back to taking
// orders, a second device never saw it, and place_order only checked the
// opening hours. vendor_set_busy writes vendors.is_busy with an end time, and
// vendor_busy reads it back as the server sees it, so the screen shows the
// pause every device agrees on.
import type { SupabaseClient } from '@supabase/supabase-js';

export interface BusyState {
  isBusy: boolean;
  /** When the pause ends; null while it lasts until the vendor resumes. */
  untilIso: string | null;
}

export interface BusyRepository {
  read(vendorId: string): Promise<BusyState>;
  set(vendorId: string, busy: boolean, minutes: number | null): Promise<BusyState>;
}

export class BusyError extends Error {
  /** The server code after 'vendor_order:', or 'unknown'. */
  readonly code: string;
  constructor(code: string) {
    super(code);
    this.code = code;
  }
}

function failure(message: string): BusyError {
  const match = /^vendor_order:(\w+)/.exec(message);
  return new BusyError(match ? match[1] : 'unknown');
}

interface RawBusy {
  is_busy: boolean;
  busy_until: string | null;
}

const state = (raw: RawBusy): BusyState => ({
  isBusy: raw.is_busy === true,
  untilIso: raw.busy_until ?? null,
});

export function createSupabaseBusyRepository(client: SupabaseClient): BusyRepository {
  return {
    async read(vendorId: string): Promise<BusyState> {
      const { data, error } = await client.rpc('vendor_busy', { p_vendor_id: vendorId });
      if (error) throw failure(error.message);
      return state(data as RawBusy);
    },

    async set(vendorId: string, busy: boolean, minutes: number | null): Promise<BusyState> {
      const { data, error } = await client.rpc('vendor_set_busy', {
        p_vendor_id: vendorId,
        p_busy: busy,
        p_minutes: busy ? minutes : null,
      });
      if (error) throw failure(error.message);
      return state(data as RawBusy);
    },
  };
}

/** The demo build has no server: the pause lives as long as the page does. */
export class MockBusyRepository implements BusyRepository {
  private pausedUntil: string | null = null;
  private paused = false;

  async read(): Promise<BusyState> {
    return { isBusy: this.paused, untilIso: this.pausedUntil };
  }

  async set(_vendorId: string, busy: boolean, minutes: number | null): Promise<BusyState> {
    this.paused = busy;
    this.pausedUntil =
      busy && minutes !== null ? new Date(Date.now() + minutes * 60_000).toISOString() : null;
    return { isBusy: busy, untilIso: this.pausedUntil };
  }
}
