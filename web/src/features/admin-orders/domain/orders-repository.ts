// Seam for the orders list. Supabase version: a select on orders with its
// parts' vendor names, filtered by derived_status, keyset-paged on
// (placed_at, id); the steps come from status_steps.
import type { AdminOrderRow, OrderStatusStep, OrdersPage, OrdersPageQuery } from './orders';

export interface AdminOrdersRepository {
  statuses(): Promise<OrderStatusStep[]>;
  page(query: OrdersPageQuery): Promise<OrdersPage>;
}

export type { AdminOrderRow };
