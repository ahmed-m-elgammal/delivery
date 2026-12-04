import type { SupabaseClient } from '@supabase/supabase-js';
import type {
  BoardQuery,
  OrdersListPage,
  OrdersRealtimeHandlers,
  OrdersRepository,
} from '../domain/orders-repository';
import { isOnBoard, parseBoard, parseCard, type RawBoard, type RawCard } from '../domain/order-card';
import type { OrdersBoard, VendorOrder } from '../domain/types';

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
 * functions from migration 0050; the live feed is one Realtime channel on
 * order_parts filtered to the branch. The feed carries the part row only, so
 * each change fetches that one card. There is no timer anywhere in here.
 */
export function createSupabaseOrdersRepository(client: SupabaseClient): OrdersRepository {
  // the board keys cards by their short number, the server by the part id
  const partIdByNumber = new Map<string, string>();
  const numberByPartId = new Map<string, string>();

  function remember(raw: RawCard): void {
    partIdByNumber.set(raw.number, raw.part_id);
    numberByPartId.set(raw.part_id, raw.number);
  }

  function partIdFor(orderNumber: string): string {
    const id = partIdByNumber.get(orderNumber);
    if (!id) throw new OrdersError('part_not_found');
    return id;
  }

  async function act(orderNumber: string, action: 'accept' | 'reject' | 'ready'): Promise<RawCard> {
    const { data, error } = await client.rpc('vendor_order_action', {
      p_part_id: partIdFor(orderNumber),
      p_action: action,
    });
    if (error) throw failure(error.message);
    return data as RawCard;
  }

  async function loadBoard(query: BoardQuery): Promise<OrdersBoard> {
    const { data, error } = await client.rpc('vendor_board', { p_branch_id: query.branchId });
    if (error) throw failure(error.message);
    const raw = data as RawBoard;
    raw.orders.forEach(remember);
    return parseBoard(raw);
  }

  return {
    loadBoard,

    subscribe(query: BoardQuery, handlers: OrdersRealtimeHandlers): () => void {
      handlers.onConnectionChange('connecting');
      let closed = false;

      async function onChange(partId: string, deleted: boolean): Promise<void> {
        const known = numberByPartId.get(partId);
        if (deleted) {
          if (known) handlers.onOrderRemoved(known);
          return;
        }
        const { data, error } = await client.rpc('vendor_board_card', { p_part_id: partId });
        if (closed || error) return;
        if (!data) {
          // left the board (rejected, picked up, held): drop it if we had it
          if (known) handlers.onOrderRemoved(known);
          return;
        }
        const raw = data as RawCard;
        if (!isOnBoard(raw.status)) {
          handlers.onOrderRemoved(raw.number);
          return;
        }
        remember(raw);
        handlers.onOrderUpserted(parseCard(raw));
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
            const row = (payload.eventType === 'DELETE' ? payload.old : payload.new) as {
              id?: string;
            };
            if (row?.id) void onChange(row.id, payload.eventType === 'DELETE');
          },
        )
        .subscribe((status) => {
          if (closed) return;
          if (status === 'SUBSCRIBED') {
            // one snapshot on every (re)connect, so nothing missed while the
            // socket was down stays missing; this is not a poll
            handlers.onConnectionChange('live');
            void loadBoard(query)
              .then((board) => {
                if (!closed) handlers.onSnapshot(board);
              })
              .catch(() => {
                if (!closed) handlers.onConnectionChange('reconnecting');
              });
          } else {
            handlers.onConnectionChange('reconnecting');
          }
        });

      // A part that becomes held after the vendor saw it gets no event (RLS hides
      // the row), so the board is re-read when the tab comes back to the
      // foreground. A user action, not a timer.
      const onVisible = () => {
        if (document.visibilityState !== 'visible' || closed) return;
        void loadBoard(query)
          .then((board) => {
            if (!closed) handlers.onSnapshot(board);
          })
          .catch(() => {});
      };
      document.addEventListener('visibilitychange', onVisible);

      return () => {
        document.removeEventListener('visibilitychange', onVisible);
        closed = true;
        void client.removeChannel(channel);
      };
    },

    async accept(orderNumber: string): Promise<VendorOrder> {
      return parseCard(await act(orderNumber, 'accept'));
    },

    async reject(orderNumber: string): Promise<void> {
      await act(orderNumber, 'reject');
    },

    async markReady(orderNumber: string): Promise<VendorOrder> {
      return parseCard(await act(orderNumber, 'ready'));
    },

    async list(): Promise<OrdersListPage> {
      // The history view is a later screen; it gets its own paginated read.
      throw new OrdersError('list_not_built');
    },
  };
}
