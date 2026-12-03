// The seam between the vendor screens and the orders backend. Screens and
// hooks depend on this interface only, exactly like the Flutter app's
// repositories, so the mock fixture source can be swapped for the Supabase
// implementation without touching a screen.
//
// Supabase implementation notes (docs/dashboard-realtime.md, Ali 52847765:
// live updates over Realtime, no polling; small queries and payloads):
// - loadBoard: one select on the `vendor_board_orders` view filtered by
//   vendor/branch, active statuses only, card columns only.
// - subscribe: one Realtime channel per vendor, postgres_changes on the
//   orders/order_parts rows for that vendor, RLS scoped. No setInterval, no
//   refetch loop.
// - accept/reject/markReady: one rpc each; the server writes the event row and
//   the status, then Realtime carries the change back.
// - list: keyset pagination (range + cursor) with server-side status and date
//   filters, for the history and audit views that come later. Never a full
//   table read into the browser.
import type {
  ConnectionState,
  OrderStatus,
  OrdersBoard,
  VendorOrder,
} from './types';

export interface BoardQuery {
  vendorId: string;
  branchId: string;
  /** True when the branch paused new orders; the backend sends none. */
  paused?: boolean;
}

export interface OrdersListQuery {
  vendorId: string;
  status?: OrderStatus[];
  fromIso?: string;
  toIso?: string;
  cursor?: string | null;
  limit?: number;
}

export interface OrdersListPage {
  orders: VendorOrder[];
  nextCursor: string | null;
}

export interface OrdersRealtimeHandlers {
  onSnapshot: (board: OrdersBoard) => void;
  onOrderUpserted: (order: VendorOrder) => void;
  onOrderRemoved: (orderNumber: string) => void;
  onConnectionChange: (state: ConnectionState) => void;
}

export interface OrdersRepository {
  loadBoard(query: BoardQuery): Promise<OrdersBoard>;
  /** Opens the live stream. Returns the unsubscribe function. */
  subscribe(query: BoardQuery, handlers: OrdersRealtimeHandlers): () => void;
  accept(orderNumber: string): Promise<VendorOrder>;
  reject(orderNumber: string): Promise<void>;
  markReady(orderNumber: string): Promise<VendorOrder>;
  /** Server-paginated history read; not used by the live board. */
  list(query: OrdersListQuery): Promise<OrdersListPage>;
}
