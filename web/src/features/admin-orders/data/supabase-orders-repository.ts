import type { SupabaseClient } from '@supabase/supabase-js';
import type { ActionResult } from '../domain/order-actions.ts';
import { isSearching, normalizeQuery } from '../domain/orders-search.ts';
import type { AdminOrdersRepository } from '../domain/orders-repository.ts';
import { createRefusalApi } from './refusal-api.ts';
import {
  failureOf,
  mergeSteps,
  parseOrderRow,
  parseOrderRows,
  parseRiders,
  type StatusStepRow,
} from './order-row.ts';

/**
 * Runs on the signed-in admin's own session. Every read and write is an admin_*
 * function from migration 0053 that checks the admin role itself, so a caller
 * who is not an admin gets a refusal and no rows.
 */
export function createSupabaseAdminOrdersRepository(client: SupabaseClient): AdminOrdersRepository {
  async function write(name: string, args: Record<string, unknown>): Promise<ActionResult> {
    const { data, error } = await client.rpc(name, args);
    if (error) return { ok: false, reason: failureOf(error) };
    const row = parseOrderRow(data);
    return row ? { ok: true, row } : { ok: false, reason: 'unavailable' };
  }

  const refusals = createRefusalApi(client);

  return {
    async statuses() {
      const { data, error } = await client
        .from('status_steps')
        .select('code, position, is_terminal, kind');
      if (error) throw new Error(error.message);
      return mergeSteps((data ?? []) as StatusStepRow[]);
    },
    async page(query) {
      const search = query.search;
      // Without filters the plain page read is used, so the list works as before.
      // A status pill is a filter too: 0136 counts a status-only call, and the
      // admin who set it expects to know how many of how many, so it takes the
      // search read and gets its total.
      const { data, error } = query.held
        ? // the held list is its own read (0201): the same predicate the
          // dashboard figure counts, newest first with the same cursor, so the
          // link opens the complete list however many pages of ordinary orders
          // sit around it
          await client.rpc('admin_held_orders', { p_cursor: query.cursor, p_size: query.size })
        : search && (isSearching(search) || query.statusCode !== null)
          ? await client.rpc('admin_orders_search', {
              p_status: query.statusCode,
              p_from: search.from || null,
              p_to: search.to || null,
              p_fulfilment: search.fulfilment,
              p_query: normalizeQuery(search.query) || null,
              p_cursor: query.cursor,
              p_size: query.size,
            })
          : await client.rpc('admin_orders_page', {
              p_status: query.statusCode,
              p_cursor: query.cursor,
              p_size: query.size,
            });
      if (error) throw new Error(error.message);
      const body = (data ?? {}) as { rows?: unknown; nextCursor?: unknown; total?: unknown };
      return {
        rows: parseOrderRows(body.rows),
        nextCursor: typeof body.nextCursor === 'string' ? body.nextCursor : null,
        total: typeof body.total === 'number' ? body.total : null,
      };
    },
    async listRiders() {
      const { data, error } = await client.rpc('admin_list_riders');
      if (error) throw new Error(error.message);
      return parseRiders(data);
    },
    assignRider: (orderId, riderId) =>
      write('admin_assign_rider', { p_order_id: orderId, p_rider_id: riderId }),
    cancelOrder: (orderId, reason) =>
      write('admin_cancel_order', { p_order_id: orderId, p_reason: reason ?? '' }),
    confirmOrder: (orderId, note) =>
      write('admin_confirm_order', { p_order_id: orderId, p_note: note }),
    listParts: (orderId) => refusals.listParts(orderId),
    listRefusalReasons: () => refusals.reasons(),
    async recordRefusal(orderId, partId, reasonCode, note) {
      const result = await refusals.record(partId, reasonCode, note);
      if (!result.ok) return result;
      const row = await refusals.readRow(orderId);
      return row ? { ok: true, row } : { ok: true };
    },
  };
}
