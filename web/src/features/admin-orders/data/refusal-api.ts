import type { SupabaseClient } from '@supabase/supabase-js';
import { refusalFailureFor, type OrderPart, type RefusalResult } from '../domain/refusal.ts';
import { parseOrderRow } from './order-row.ts';
import type { AdminOrderRow } from '../domain/orders.ts';

interface PartRow {
  id: string;
  status_code: string;
  vendors: { name?: { ar?: string; en?: string } } | { name?: { ar?: string; en?: string } }[] | null;
}

export function parseParts(rows: PartRow[]): OrderPart[] {
  return rows.map((row) => {
    const vendor = Array.isArray(row.vendors) ? row.vendors[0] : row.vendors;
    const name = vendor?.name ?? {};
    return {
      id: row.id,
      vendorNameAr: name.ar ?? name.en ?? '',
      vendorNameEn: name.en ?? name.ar ?? '',
      statusCode: row.status_code,
    };
  });
}

/** The admin's own session: parts are read through the order_parts policy, the write is one rpc. */
export function createRefusalApi(client: SupabaseClient) {
  return {
    async listParts(orderId: string): Promise<OrderPart[]> {
      const { data, error } = await client
        .from('order_parts')
        .select('id, status_code, vendors(name)')
        .eq('order_id', orderId)
        .order('created_at', { ascending: true });
      if (error) throw new Error(error.message);
      return parseParts((data ?? []) as unknown as PartRow[]);
    },
    async record(partId: string, reason: string): Promise<RefusalResult> {
      const trimmed = reason.trim();
      const { error } = await client.rpc('admin_record_refusal', {
        p_part_id: partId,
        p_reason: trimmed === '' ? null : trimmed,
      });
      return error ? { ok: false, reason: refusalFailureFor(error) } : { ok: true };
    },
    async readRow(orderId: string): Promise<AdminOrderRow | null> {
      const { data, error } = await client.rpc('admin_order_row', { p_order_id: orderId });
      return error ? null : parseOrderRow(data);
    },
  };
}
