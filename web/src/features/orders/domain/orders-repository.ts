// The seam between the vendor screens and the orders backend. Screens and
// hooks depend on this interface only, exactly like the Flutter app's
// repositories, so the mock fixture source can be swapped for the Supabase
// implementation without touching a screen.
//
// Supabase implementation notes (docs/dashboard-realtime.md, Ali 52847765:
// live updates over Realtime, no polling; small queries and payloads):
// - loadBoard: one rpc on vendor_board (0050/0058) for the branch.
// - subscribe: one Realtime channel per vendor, postgres_changes on
//   order_parts for that branch, RLS scoped. No setInterval, no refetch loop.
// - accept/reject/markReady/advance: one rpc each; the server writes the event
//   row and the status, then Realtime carries the change back.
// - history: one rpc on vendor_order_history (0058) for one branch and one
//   Cairo day. The function takes both, and p_branch_id has no default, so the
//   branch is not optional: a call that sends only the day is refused by
//   PostgREST before it reaches the function. The day's list is bounded by the
//   day, so it needs no cursor; an older day is read by asking for that day.
import type {
  ConnectionState,
  OrderStatus,
  OrdersBoard,
  VendorOrder,
  VendorStep,
} from './types';
import type { OrderDay } from './history';

export interface BoardQuery {
  vendorId: string;
  branchId: string;
  /** True when the branch paused new orders; the backend sends none. */
  paused?: boolean;
}

export interface OrdersRealtimeHandlers {
  onSnapshot: (board: OrdersBoard) => void;
  onOrderUpserted: (order: VendorOrder) => void;
  onOrderRemoved: (partId: string) => void;
  onConnectionChange: (state: ConnectionState) => void;
}

export interface OrdersRepository {
  loadBoard(query: BoardQuery): Promise<OrdersBoard>;
  /** Opens the live stream. Returns the unsubscribe function. */
  subscribe(query: BoardQuery, handlers: OrdersRealtimeHandlers): () => void;
  accept(partId: string): Promise<VendorOrder>;
  reject(partId: string): Promise<void>;
  markReady(partId: string): Promise<VendorOrder>;
  /** collected, picked_up, on_the_way, delivered: the vendor's own steps. */
  advance(partId: string, step: VendorStep): Promise<VendorOrder>;
  /**
   * One Cairo day of one branch's orders with its reconcile.
   *
   * The branch is a parameter, not something the backend infers: the same
   * person can work at two branches, and vendor_order_history resolves the
   * vendor it checks membership against from the branch it is given.
   */
  history(branchId: string, day: string): Promise<OrderDay>;
}

/** The columns a board holds, in the order the screen shows them. */
export const BOARD_STATUSES: OrderStatus[] = ['new', 'preparing', 'ready', 'out'];
