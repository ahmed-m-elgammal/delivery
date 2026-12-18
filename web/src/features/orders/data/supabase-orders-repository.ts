import type { SupabaseClient } from '@supabase/supabase-js';
import type {
  BoardQuery,
  OrdersRealtimeHandlers,
  OrdersRepository,
} from '../domain/orders-repository';
import { isOnBoard, parseBoard, parseCard, type RawBoard, type RawCard } from '../domain/order-card.ts';
import { parseHistory, type OrderDay, type RawHistory } from '../domain/history.ts';
import type { OrdersBoard, VendorOrder, VendorStep } from '../domain/types';

/** How often a board that still looks connected re-reads itself, in case the feed went quiet. */
const SILENT_FEED_RECHECK_MS = 60_000;

/** The tab is visible, and true under a test runner that has no document. */
const visible = () => typeof document === 'undefined' || document.visibilityState === 'visible';

export class OrdersError extends Error {
  /** The server code after 'vendor_order:', or 'unknown'. */
  readonly code: string;
  constructor(code: string) {
    super(code);
    this.code = code;
  }
}

function failure(message: string): OrdersError {
  const match = /^vendor_order:(\w+)/.exec(message);
  return new OrdersError(match ? match[1] : 'unknown');
}

/**
 * Runs on the signed-in vendor's session. Reads and writes go through the
 * functions from migrations 0050 and 0058; the live feed is one Realtime
 * channel on order_parts filtered to the branch. The feed carries the part row
 * only, so each change fetches that one card. There is no timer anywhere in
 * here.
 *
 * A card is identified by its part id. One order can have a part per vendor and
 * both parts carry the same order code, so nothing here keys by the code.
 *
 * A board showing cards while the connection still reads 'connecting' has
 * painted from a read that has not been confirmed yet: that is the paint, not a
 * live feed, and 'live' is what says the backend is listening.
 */
export function createSupabaseOrdersRepository(client: SupabaseClient): OrdersRepository {
  async function fetchCard(partId: string): Promise<RawCard | null> {
    const { data, error } = await client.rpc('vendor_board_card', { p_part_id: partId });
    if (error) throw failure(error.message);
    return (data as RawCard | null) ?? null;
  }

  async function act(partId: string, action: string): Promise<RawCard> {
    const { data, error } = await client.rpc('vendor_order_action', {
      p_part_id: partId,
      p_action: action,
    });
    if (error) throw failure(error.message);
    return data as RawCard;
  }

  async function loadBoard(query: BoardQuery): Promise<OrdersBoard> {
    const { data, error } = await client.rpc('vendor_board', { p_branch_id: query.branchId });
    if (error) throw failure(error.message);
    return parseBoard(data as RawBoard);
  }

  return {
    loadBoard,

    subscribe(query: BoardQuery, handlers: OrdersRealtimeHandlers): () => void {
      handlers.onConnectionChange('connecting');
      let closed = false;
      // Two snapshots can be in the air at once (the paint, then the reconcile),
      // and they can finish in either order, so each one carries a generation.
      // A snapshot is applied only if its generation is newer than the newest one
      // already applied: an older read landing late must never repaint the board
      // with what it saw first, which would drop an order placed in between.
      let issued = 0;
      let newestApplied = 0;
      // A snapshot is a read at one moment. An event that lands after that moment
      // but before the answer returns is newer than the read, so applying it
      // straight away would let the read overwrite it. Ids are held against every
      // read that is in flight and replayed once those reads have settled, which
      // loses nothing and (because replay reads the row itself) applies a row
      // that is also in a snapshot exactly once.
      const inFlight = new Map<number, Set<string>>();

      async function deliver(partId: string): Promise<void> {
        let raw: RawCard | null;
        try {
          raw = await fetchCard(partId);
        } catch {
          return; // a transient read error leaves the card as it is
        }
        if (closed) return;
        if (!raw || !isOnBoard(raw.status)) {
          // left the board (rejected, picked up, held), or not ours any more
          handlers.onOrderRemoved(partId);
          return;
        }
        handlers.onOrderUpserted(parseCard(raw));
      }

      async function snapshot(): Promise<void> {
        const generation = ++issued;
        const mine = new Set<string>();
        inFlight.set(generation, mine);
        let board: OrdersBoard;
        try {
          board = await loadBoard(query);
        } catch (error) {
          inFlight.delete(generation);
          // a read that failed still held ids: they are the only record of what
          // changed while it was open, so they must not be dropped. An older read
          // that is still open holds the same ids and will apply them when it
          // lands, which is the better moment: after the board that predates them.
          // Only when nothing older is open does this read have to apply them.
          const olderOpen = [...inFlight.keys()].some((open) => open < generation);
          if (!olderOpen) for (const partId of mine) await deliver(partId);
          throw error;
        }
        inFlight.delete(generation);
        if (closed) return;
        if (generation <= newestApplied) {
          // an older read finishing late: its ids are still news, its board is
          // not
          for (const partId of mine) await deliver(partId);
          return;
        }
        newestApplied = generation;
        handlers.onSnapshot(board);
        // this read has replayed everything it held, and every open read held the
        // same ids, so the older ones still open no longer need them: without
        // this an older read landing late would apply the same row a second time
        for (const [older, held] of inFlight) {
          if (older < generation) held.clear();
        }
        for (const partId of mine) await deliver(partId);
      }

      const channel = client
        .channel(`vendor-board:${query.branchId}`)
        .on(
          'postgres_changes',
          {
            event: '*',
            schema: 'public',
            table: 'order_parts',
            filter: `branch_id=eq.${query.branchId}`,
          },
          (payload) => {
            if (closed) return;
            if (payload.eventType === 'DELETE') {
              const gone = (payload.old as { id?: string }).id;
              if (gone) handlers.onOrderRemoved(gone);
              return;
            }
            const partId = (payload.new as { id?: string }).id;
            if (!partId) return;
            if (inFlight.size === 0) {
              void deliver(partId);
              return;
            }
            // a read is open and may be older than this change: hold the id for
            // every open read, so whichever settles replays it
            for (const held of inFlight.values()) held.add(partId);
          },
        )
        .subscribe((status) => {
          if (closed) return;
          if (status === 'SUBSCRIBED') {
            // one snapshot on every (re)connect, so nothing missed while the
            // socket was down stays missing; this is not a poll
            handlers.onConnectionChange('live');
            void snapshot().catch(() => {
              if (!closed) handlers.onConnectionChange('reconnecting');
            });
          } else {
            handlers.onConnectionChange('reconnecting');
          }
        });

      // Paint from a snapshot straight away instead of waiting for the
      // confirmation: a vendor staring at an empty board while the socket
      // settles is a worse bug than the one this fixes. The snapshot below, on
      // SUBSCRIBED, is the reconcile read, and anything written in between is
      // caught by it because it is newer than the first.
      void snapshot().catch(() => {
        // no board yet; the confirmation's snapshot is the retry
      });

      // A part that becomes held after the vendor saw it gets no event (RLS hides
      // the row), so the board is re-read when the tab comes back to the
      // foreground. A user action, not a timer.
      const onVisible = () => {
        if (document.visibilityState !== 'visible' || closed) return;
        void snapshot().catch(() => {});
      };
      document.addEventListener('visibilitychange', onVisible);

      // The socket can stay open and subscribed while the server stops
      // delivering - the test project did exactly that on 17 Dec, SUBSCRIBED and
      // silent. Nothing above catches it: the channel never reconnects, so no
      // snapshot runs, and a new order would sit unseen until the vendor touched
      // something. One slow re-read, only while the tab is visible, bounds that
      // gap; it changes nothing on screen when the feed is healthy.
      const safetyNet = setInterval(() => {
        if (closed || !visible()) return;
        void snapshot().then(
          () => {
            if (!closed) handlers.onConnectionChange('live');
          },
          () => {
            // This net exists so a quiet feed cannot hide an order. A re-read
            // that fails is the same failure, so it must not leave the board
            // looking live: it drives the board's existing stale marker and
            // nothing else.
            if (!closed) handlers.onConnectionChange('reconnecting');
          },
        );
      }, SILENT_FEED_RECHECK_MS);

      return () => {
        clearInterval(safetyNet);
        document.removeEventListener('visibilitychange', onVisible);
        closed = true;
        void client.removeChannel(channel);
      };
    },

    async accept(partId: string): Promise<VendorOrder> {
      return parseCard(await act(partId, 'accept'));
    },

    async reject(partId: string): Promise<void> {
      await act(partId, 'reject');
    },

    async markReady(partId: string): Promise<VendorOrder> {
      return parseCard(await act(partId, 'ready'));
    },

    async advance(partId: string, step: VendorStep): Promise<VendorOrder> {
      return parseCard(await act(partId, step));
    },

    async history(branchId: string, day: string): Promise<OrderDay> {
      // both arguments: vendor_order_history(p_branch_id uuid, p_day date) has
      // no default on the branch, so a day-only call never resolves
      const { data, error } = await client.rpc('vendor_order_history', {
        p_branch_id: branchId,
        p_day: day,
      });
      if (error) throw failure(error.message);
      return parseHistory(data as RawHistory);
    },
  };
}
