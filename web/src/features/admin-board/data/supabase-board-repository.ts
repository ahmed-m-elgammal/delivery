import type { SupabaseClient } from '@supabase/supabase-js';
import { parseOrderRow, parseOrderRows } from '../../admin-orders/data/order-row.ts';
import type { AdminBoardRepository } from '../domain/board-repository.ts';

const CHANNEL = 'admin-board-orders';

/** How often a board that still looks connected re-reads itself, in case the feed went quiet. */
const SILENT_FEED_RECHECK_MS = 60_000;

/** The tab is visible, and true under a test runner that has no document. */
const visible = () => typeof document === 'undefined' || document.visibilityState === 'visible';

/**
 * One snapshot of the open orders, then one Realtime channel on orders
 * (docs/dashboard-realtime.md). A change carries only the order id: the card
 * row is read again through admin_order_row, so the payload stays small and the
 * admin check runs on every read. Each time the channel (re)connects the
 * snapshot is read again, so a gap while offline is filled.
 */
export function createSupabaseBoardRepository(client: SupabaseClient): AdminBoardRepository {
  return {
    subscribe(handlers) {
      let closed = false;
      const refresh = async (orderId: string) => {
        const { data } = await client.rpc('admin_order_row', { p_order_id: orderId });
        const row = parseOrderRow(data);
        if (!closed && row) handlers.onUpsert(row);
      };
      const snapshot = async () => {
        const { data, error } = await client.rpc('admin_open_orders');
        if (closed) return;
        if (error) handlers.onConnectionChange('offline');
        else handlers.onSnapshot(parseOrderRows(data));
      };
      handlers.onConnectionChange('connecting');
      const channel = client
        .channel(CHANNEL)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'orders' }, (payload) => {
          const id = (payload.new as { id?: unknown } | null)?.id;
          if (typeof id === 'string') void refresh(id);
        })
        .subscribe((state) => {
          if (closed) return;
          if (state === 'SUBSCRIBED') {
            handlers.onConnectionChange('live');
            void snapshot();
          } else if (state === 'CHANNEL_ERROR' || state === 'TIMED_OUT' || state === 'CLOSED') {
            handlers.onConnectionChange('offline');
          }
        });
      // Same gap as the vendor board: a channel that stays SUBSCRIBED while the
      // server stops delivering never reconnects, so no snapshot runs and a new
      // order is invisible to the admin until something else refreshes. One slow
      // re-read while the tab is visible bounds it; no UI change, no new
      // dependency, and nothing on screen changes when the feed is healthy.
      const safetyNet = setInterval(() => {
        if (closed || !visible()) return;
        void snapshot().catch(() => {});
      }, SILENT_FEED_RECHECK_MS);

      return () => {
        clearInterval(safetyNet);
        closed = true;
        void client.removeChannel(channel);
      };
    },
  };
}
