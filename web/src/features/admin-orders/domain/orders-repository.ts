// Seam for the orders screens. Supabase version: a select on orders with its
// parts' vendor names, customer, address and rider, filtered by derived_status
// and keyset-paged on (placed_at, id); the steps come from status_steps.
// Writes are one rpc each, checked by the server: admin_assign_rider and admin_cancel_order (0053).
import type { ActionResult, AdminRider } from './order-actions';
import type { OrderPart, RefusalReason, RefusalResult } from './refusal';
import type { AdminOrderRow, OrderStatusStep, OrdersPage, OrdersPageQuery } from './orders';

export interface AdminOrdersRepository {
  statuses(): Promise<OrderStatusStep[]>;
  page(query: OrdersPageQuery): Promise<OrdersPage>;
  listRiders(): Promise<AdminRider[]>;
  assignRider(orderId: string, riderId: string): Promise<ActionResult>;
  cancelOrder(orderId: string, reason?: string): Promise<ActionResult>;
  /** admin_confirm_order (0198): releases the hold a flagged customer's order waits on. */
  confirmOrder(orderId: string, note: string): Promise<ActionResult>;
  listParts(orderId: string): Promise<OrderPart[]>;
  /** Records the refusal, then returns the order as it stands now (null if it cannot be read back). */
  listRefusalReasons(): Promise<RefusalReason[]>;
  recordRefusal(
    orderId: string,
    partId: string,
    reasonCode: string,
    note: string,
  ): Promise<RefusalResult & { row?: AdminOrderRow }>;
}

export type { AdminOrderRow };
