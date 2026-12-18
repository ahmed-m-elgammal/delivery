// The Realtime channel the dashboards cycle watches with, and the small helpers
// around it. Split out of dashboards-cycle-live.mts to keep that file to the legs
// it runs (AGENTS.md rule 4); nothing here knows what a leg is.
//
// Readiness is the backend's own postgres_changes confirmation and nothing else.
// The socket joining is not the backend listening: a write made in between is
// delivered to nobody, which is exactly what the failing nightly caught.
import type { RealtimeChannel, SupabaseClient } from '@supabase/supabase-js';

export interface LiveEvent {
  type: string;
  row: Record<string, unknown>;
}

export const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

export function watch(client: SupabaseClient, table: string, column?: string, value?: string) {
  const events: LiveEvent[] = [];
  const statuses: string[] = [];
  // Why we decided the channel was ready. SUBSCRIBED only means the socket
  // joined; Supabase documents a gap between that and the backend's replication
  // listener actually streaming, and a write made inside the gap is lost
  // (Postgres Changes troubleshooting, step 6). The readiness signal is the
  // system message carrying extension 'postgres_changes' and status 'ok'; it is
  // not formally documented yet, so a fixed delay after SUBSCRIBED stays as the
  // fallback the same page offers.
  const readiness: string[] = [];
  // Every system message the channel emits, verbatim. The pool-size theory
  // shows up here as a postgres_changes error ("Too many database timeouts"),
  // and the readiness signal is one of these messages too.
  const system: string[] = [];
  let settled = false;
  let markReady: () => void = () => {};
  const ready = new Promise<void>((resolve) => {
    markReady = resolve;
  });
  const fire = (why: string) => {
    if (settled) return;
    settled = true;
    readiness.push(why);
    markReady();
  };
  // realtime-js types the 'system' listener, but the installed version's
  // overloads do not expose it, so the channel is widened just far enough to
  // add it and narrowed straight back to the channel type the client wants.
  type WithSystem = {
    on: (type: 'system', filter: Record<string, never>, cb: (payload: unknown) => void) => RealtimeChannel;
  };
  const base = client
    .channel(`e2e-live:${table}:${value ?? 'all'}`)
    .on(
      'postgres_changes',
      {
        event: '*',
        schema: 'public',
        table,
        ...(column && value ? { filter: `${column}=eq.${value}` } : {}),
      },
      (payload) => {
        events.push({ type: payload.eventType, row: (payload.new ?? {}) as Record<string, unknown> });
      },
    );
  const channel = (base as unknown as WithSystem)
    .on('system', {}, (payload) => {
      system.push(JSON.stringify(payload));
      console.log(`[live ${table}${value ? ` ${column}=${value}` : ''}] system ${JSON.stringify(payload)}`);
      const message = payload as { extension?: string; status?: string };
      if (message.extension === 'postgres_changes' && message.status === 'ok') {
        fire('system message: postgres_changes listening');
      }
    })
    .subscribe((status) => {
      statuses.push(status);
      // Nothing here makes the channel ready. A fixed delay after SUBSCRIBED is
      // not a readiness signal: the socket joining and the backend listening are
      // two different moments, and a write made in between is delivered to
      // nobody. Readiness is the backend's own postgres_changes confirmation and
      // nothing else, which is why the 1000ms fallback that used to sit here is
      // gone: it made channels ready that had never confirmed, and the two that
      // missed the insert in the failing run were exactly the two it had waved
      // through.
    });
  return {
    events,
    statuses,
    readiness,
    system,
    ready,
    stop: () => {
      void client.removeChannel(channel);
    },
  };
}


export async function waitFor(events: LiveEvent[], match: (e: LiveEvent) => boolean, ms: number) {
  const started = Date.now();
  while (Date.now() - started < ms) {
    const hit = events.find(match);
    if (hit) return hit;
    await sleep(250);
  }
  return null;
}
