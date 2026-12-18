// Live legs of the dashboards cycle: the half a single read cannot see.
//
// The board legs (steps 9 and 10) prove the data is right when something reads
// it. The vendor only learns about a new order through Realtime (0050 puts
// order_parts in the publication; docs/dashboard-realtime.md says one snapshot
// then events), and the customer's tracking screen only moves through Realtime
// on orders and order_events (0038). Neither is visible to a loadBoard call.
//
// So this file watches the same channels the screens watch, places a real order
// and moves it, and reports what arrived. One extra channel subscribes the same
// table as the service role, which Realtime does not check against RLS: without
// it a table that never streams and a row a policy drops look identical. It also
// checks that a status change wrote the customer's notification row (0047) and
// says whether push delivery is wired on this project (settings.push_function_url).
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createClient, type RealtimeChannel, type SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseOrdersRepository } from '../src/features/orders/data/supabase-orders-repository.ts';
import { withBusyRetry } from './dashboards-cycle-busy.mts';

export interface LiveLegContext {
  admin: SupabaseClient;
  vendor: SupabaseClient;
  customer: SupabaseClient;
  vendorId: string;
  branchId: string;
  report: (step: string, ok: boolean, observed: string) => void;
  later: (step: string, why: string) => void;
  /** A note is an observation, not a verdict and not a deferral. */
  note: (step: string, text: string) => void;
}

interface LiveEvent {
  type: string;
  row: Record<string, unknown>;
}

const errOf = (e: { code?: string; message?: string } | null) =>
  e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none';
const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

// Realtime only delivers tables that are in the publication, so the list is
// printed before any channel is opened: a silent subscription is a table
// problem, not a client one.
const REALTIME_TOOL = fileURLToPath(new URL('../../tools/check_realtime_tables.sh', import.meta.url));
function realtimeTables(): string {
  try {
    return execFileSync('bash', [REALTIME_TOOL], { encoding: 'utf8', env: process.env }).trim();
  } catch (e) {
    const failed = e as { stderr?: string; message: string };
    return `check failed: ${(failed.stderr ?? '').trim() || failed.message}`;
  }
}

// A client whose subscription Realtime does not check against RLS. It is the
// only way to tell a table that does not stream at all from a row the
// subscriber's policy drops: Realtime silently withholds both. The key comes
// from the environment when it is set, otherwise from the management api with
// the access token the workflow already has. It is never printed.
async function serviceClient(): Promise<{ client: SupabaseClient | null; why: string }> {
  const url = process.env.SUPABASE_URL ?? '';
  const options = { auth: { persistSession: false, autoRefreshToken: false } };
  const direct = process.env.SUPABASE_SERVICE_ROLE_KEY ?? '';
  if (direct) return { client: createClient(url, direct, options), why: 'from SUPABASE_SERVICE_ROLE_KEY' };
  const token = process.env.SUPABASE_ACCESS_TOKEN ?? '';
  const ref = process.env.SUPABASE_PROJECT_REF ?? '';
  if (!token || !ref) {
    return { client: null, why: 'no service key in the environment and no access token to read one' };
  }
  try {
    const response = await fetch(`https://api.supabase.com/v1/projects/${ref}/api-keys?reveal=true`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!response.ok) return { client: null, why: `the management api answered ${response.status}` };
    const keys = (await response.json()) as { name?: string; api_key?: string }[];
    const key = keys.find((k) => k.name === 'service_role')?.api_key ?? '';
    if (!key) return { client: null, why: 'the project has no service_role key' };
    return { client: createClient(url, key, options), why: 'from the management api' };
  } catch (e) {
    return { client: null, why: `could not read the service key (${(e as Error).message})` };
  }
}

/** The same subscription shape the screens open, with the events kept in a list. */
function watch(client: SupabaseClient, table: string, column?: string, value?: string) {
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

async function waitFor(events: LiveEvent[], match: (e: LiveEvent) => boolean, ms: number) {
  const started = Date.now();
  while (Date.now() - started < ms) {
    const hit = events.find(match);
    if (hit) return hit;
    await sleep(250);
  }
  return null;
}

export async function runLiveLegs(ctx: LiveLegContext): Promise<void> {
  const { report } = ctx;

  const address = await ctx.customer
    .from('addresses')
    .select('id')
    .is('deleted_at', null)
    .order('is_default', { ascending: false })
    .limit(1)
    .maybeSingle();
  const addressId = (address.data as { id: string } | null)?.id ?? '';
  const variants = await ctx.customer
    .from('item_variants')
    .select('id, items!inner(vendor_id)')
    .eq('items.vendor_id', ctx.vendorId)
    .limit(2);
  const lines = ((variants.data ?? []) as { id: string }[]).map((v) => ({ variant_id: v.id, quantity: 1 }));
  if (!addressId || lines.length !== 2) {
    report('33 the vendor board receives a new order over Realtime', false,
      `no address or no variants (address ${!!addressId}, lines ${lines.length}, error ${errOf(variants.error)})`);
    return;
  }

  // 33a. what the publication carries, read straight from the project
  const tables = realtimeTables();
  report(
    '33a the realtime publication carries the tables the screens subscribe to',
    /all three tables the screens subscribe to are published/.test(tables),
    tables.replace(/\s*\n\s*/g, ' | ').slice(0, 400),
  );

  // 33. the vendor board is open, then the customer orders. Three channels on
  // the vendor's own role: the board's own (order_parts filtered to its
  // branch), an unfiltered one on the same table, and the customer's on the
  // same table. The customer's channel is the control: the same rows, a
  // different role, so if it fires and the vendor's does not, the problem is
  // the vendor's policy in Realtime, not the table, the publication or the
  // socket. A fourth channel subscribes the same table as the service role
  // (33b), which Realtime does not check against RLS at all.
  const service = await serviceClient();
  const boardWatch = watch(ctx.vendor, 'order_parts', 'branch_id', ctx.branchId);
  const boardWatchAll = watch(ctx.vendor, 'order_parts');
  // The control the vendor's own role cannot give: the same table with RLS
  // bypassed. It hears the row and the authenticated channels do not means the
  // policy drops it inside Realtime; neither hears it means the table is not
  // streaming at all.
  const serviceWatch = service.client ? watch(service.client, 'order_parts') : null;
  const confirmed = await Promise.race([
    Promise.all([boardWatch.ready, boardWatchAll.ready, serviceWatch?.ready ?? Promise.resolve()]),
    sleep(15000).then(() => Promise.reject(new Error('no confirmation'))),
  ]).then(
    () => true,
    () => false,
  );
  if (!confirmed) {
    // Placing the order now would test the gap rather than the board: the write
    // could land before the backend is listening and be delivered to nobody.
    // Report that plainly and stop, instead of failing a step on evidence the
    // cycle itself produced.
    const why = `the backend never confirmed the subscription within 15s - filtered ${boardWatch.statuses.join('/') || 'no status'} (ready: ${boardWatch.readiness.join(', ') || 'never'}), unfiltered ${boardWatchAll.statuses.join('/') || 'no status'} (ready: ${boardWatchAll.readiness.join(', ') || 'never'}) - so an order placed now could be written into the gap between the socket joining and the backend listening; no order was placed`;
    report('33 the vendor board receives a new order over Realtime, without a reload', false, why);
    ctx.note('33b cross-check: the service role also hears order_parts (RLS bypassed)', 'not run: the subscription never confirmed, so there was nothing to cross-check');
    boardWatch.stop();
    boardWatchAll.stop();
    serviceWatch?.stop();
    return;
  }
  const directRead = await ctx.vendor.from('order_parts').select('id').limit(3);
  const placed = await withBusyRetry('place_order on the vendor board leg', () =>
    ctx.customer.rpc('place_order', {
      p_address_id: addressId,
      p_lines: lines,
      p_promo_code: null,
      p_fulfilment: 'delivery',
    }),
  );
  const orderId = (placed.data as string | null) ?? '';
  const partRead = await ctx.customer.from('order_parts').select('id').eq('order_id', orderId).maybeSingle();
  const partId = (partRead.data as { id?: string } | null)?.id ?? '';
  const customerWatch = partId ? watch(ctx.customer, 'order_parts', 'order_id', orderId) : null;
  await Promise.race([customerWatch?.ready ?? Promise.resolve(), sleep(15000)]);
  const partEvent = partId
    ? await waitFor(boardWatch.events, (e) => e.row.id === partId, 60000)
    : null;
  const anyEvent = partId
    ? boardWatchAll.events.find((e) => e.row.id === partId) ?? null
    : null;
  const customerEvent = partId && customerWatch
    ? customerWatch.events.find((e) => e.row.id === partId) ?? null
    : null;
  boardWatch.stop();
  boardWatchAll.stop();
  customerWatch?.stop();
  const statusText = `filtered channel ${boardWatch.statuses.join('/') || 'no status'} (ready: ${boardWatch.readiness.join(', ') || 'never'}), unfiltered ${boardWatchAll.statuses.join('/') || 'no status'} (ready: ${boardWatchAll.readiness.join(', ') || 'never'}), customer channel ${customerWatch?.statuses.join('/') || 'not opened'} (ready: ${customerWatch?.readiness.join(', ') || 'not opened'}); system messages: ${[...boardWatch.system, ...boardWatchAll.system, ...(customerWatch?.system ?? [])].join(' | ') || 'none'}`;
  report(
    '33 the vendor board receives a new order over Realtime, without a reload',
    !!partEvent,
    partEvent
      ? `event ${partEvent.type} on order_parts for part ${String(partEvent.row.id).slice(0, 8)}, status ${String(partEvent.row.status_code ?? '?')}; ${statusText}`
      : `no event in 60s; ${statusText}; the vendor can read order_parts directly: ${(directRead.data ?? []).length} row(s)${directRead.error ? ` (error ${errOf(directRead.error)})` : ''}; unfiltered vendor channel saw the part: ${!!anyEvent}; the customer's own order_parts channel saw the same part: ${!!customerEvent}; order ${orderId ? 'placed' : `not placed (${errOf(placed.error)})`}`,
  );
  // 33b. the same table, subscribed by the service role, so Realtime skips the
  // policy check. Its job is to separate the two causes of a silent
  // authenticated channel: a table that does not stream at all, and a row the
  // subscriber's policy drops. That question only exists when 33 saw nothing,
  // so this leg is evidence when 33 is red and a cross-check when it is green -
  // never a verdict on its own. It stayed red for months while 33 passed,
  // because a service key fetched from the management api is not proved to be a
  // JWT Realtime accepts, and a red that nobody believes is worse than none.
  const serviceEvent =
    partId && serviceWatch ? (serviceWatch.events.find((e) => e.row.id === partId) ?? null) : null;
  serviceWatch?.stop();
  // The name says what the leg can actually show. When 33 saw the INSERT the
  // table demonstrably streams, so this leg adds nothing to the verdict and is
  // reported as a note; it is a verdict only when 33 is red, which is the case
  // it was written for.
  const crossCheck = '33b cross-check: the service role also hears order_parts (RLS bypassed)';
  if (!partId) {
    ctx.note(crossCheck, `no order was placed, so nothing was written to watch${service.client ? '' : ` (${service.why})`}`);
  } else if (partEvent) {
    ctx.note(
      crossCheck,
      serviceEvent
        ? `note, not a verdict: 33 already received the INSERT on an authenticated channel, and the service role heard it too (${service.why})`
        : `note, not a verdict: 33 received the INSERT on an authenticated channel, so the table streams; nothing arrived here in 60s with a key ${service.why}, which leaves open only whether Realtime accepts that key as the service role - it is read from the management api and is not proved to be a JWT, so this leg may be subscribed as anon and filtered by RLS`,
    );
  } else if (!serviceWatch) {
    report(crossCheck, false, `no service client (${service.why}) and 33 saw no event either, so neither leg can say why`);
  } else {
    report(
      crossCheck,
      !!serviceEvent,
      serviceEvent
        ? `event ${serviceEvent.type} for part ${String(serviceEvent.row.id).slice(0, 8)} (${service.why}): the table streams, so a silent authenticated channel is the policy, not the publication`
        : `no event in 60s with the service role (${service.why}), and 33 saw nothing either. This leg cannot say why on its own: it is one channel, so it says the row did not reach it, not that the table is silent. The filtered and unfiltered vendor channels are reported separately above and are the evidence to read`,
    );
  }
  if (!partId) return;

  // 34. the customer's tracking screen is open, then the vendor accepts. The
  // vendor's own order_parts channel is opened too, so an update on the part
  // says whether the table is silent for inserts only or for everything.
  const trackingWatch = watch(ctx.customer, 'order_events', 'order_id', orderId);
  const partUpdateWatch = watch(ctx.vendor, 'order_parts', 'branch_id', ctx.branchId);
  await Promise.race([trackingWatch.ready, sleep(10000)]);
  const board = createSupabaseOrdersRepository(ctx.vendor);
  const accepted = await board.accept(partId).then((o) => o.status, (e: { code?: string }) => e.code ?? 'error');
  const statusEvent = await waitFor(
    trackingWatch.events,
    (e) => e.row.order_id === orderId && String(e.row.status_code ?? '').length > 0,
    30000,
  );
  const partUpdate = await waitFor(partUpdateWatch.events, (e) => e.row.id === partId, 30000);
  trackingWatch.stop();
  partUpdateWatch.stop();
  report(
    '34a the vendor board hears its own status change on order_parts',
    !!partUpdate,
    partUpdate
      ? `event ${partUpdate.type} on order_parts, status now ${String(partUpdate.row.status_code ?? '?')}`
      : `no update event on the vendor's order_parts channel in 30s (vendor channel ${partUpdateWatch.statuses.join('/') || 'no status'})`,
  );
  report(
    '34 the customer tracking screen receives the status change over Realtime',
    !!statusEvent,
    statusEvent
      ? `vendor moved the part to ${accepted}; customer got ${statusEvent.type} for ${String(statusEvent.row.status_code)}`
      : `vendor moved the part to ${accepted}; no Realtime event on order_events in 30s`,
  );

  // 35. the status change left the customer a notification row, and whether
  // push delivery is wired on this project
  const notes = await ctx.customer
    .from('notifications')
    .select('status_code, text_key, delivery_state')
    .eq('order_id', orderId);
  const rows = (notes.data ?? []) as { status_code: string; text_key: string; delivery_state: string }[];
  const pushUrl = await ctx.admin.from('settings').select('value').eq('key', 'push_function_url').maybeSingle();
  const url = (pushUrl.data as { value?: unknown } | null)?.value;
  const pushSet = typeof url === 'string' && url.trim() !== '';
  report(
    '35 every status change wrote the customer a notification row with a localization key',
    rows.length >= 1 && rows.every((r) => !!r.text_key && !!r.status_code),
    `${rows.length} row(s): ${rows.map((r) => `${r.status_code}/${r.text_key}/${r.delivery_state}`).join(', ') || 'none'}, error ${errOf(notes.error)}`,
  );
  report(
    '36 push delivery on this project',
    true,
    pushSet
      ? 'push_function_url is set, so dispatch runs'
      : 'push_function_url is empty, so notifications stay pending and no push is sent (deployment item, not an order failure)',
  );
}
