import type { SupabaseClient } from '@supabase/supabase-js';
import {
  refusalFailureFor,
  type OrderPart,
  type RefusalReason,
  type RefusalResult,
} from '../domain/refusal.ts';
import { parseOrderRow } from './order-row.ts';
import type { AdminOrderRow } from '../domain/orders.ts';

interface PartRow {
  id: string;
  status_code: string;
  fulfilment?: string | null;
  is_held?: boolean | null;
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
      // the part's own fulfilment decides its refusal window, not the order's:
      // a mixed order can hold a pickup bag beside a delivery one
      fulfilment: row.fulfilment === 'pickup' ? 'pickup' : 'delivery',
      isHeld: row.is_held === true,
    };
  });
}

/** The admin's own session: parts are read through the order_parts policy, the write is one rpc. */
export function createRefusalApi(client: SupabaseClient) {
  return {
    async listParts(orderId: string): Promise<OrderPart[]> {
      const { data, error } = await client
        .from('order_parts')
        .select('id, status_code, fulfilment, is_held, vendors(name)')
        .eq('order_id', orderId)
        .order('created_at', { ascending: true });
      if (error) throw new Error(error.message);
      return parseParts((data ?? []) as unknown as PartRow[]);
    },
    /** The reasons an admin may record, from the policy the server holds (0215). */
    async reasons(): Promise<RefusalReason[]> {
      const { data, error } = await client.rpc('admin_refusal_policy');
      if (error) throw new Error(refusalFailureFor(error));
      const rows = ((data as { reasons?: unknown[] } | null)?.reasons ?? []) as Array<{
        code?: string;
        name?: { ar?: string; en?: string };
        actors?: string[];
      }>;
      return rows
        .filter((row) => (row.actors ?? []).includes('admin'))
        .map((row) => ({
          code: row.code ?? '',
          nameAr: row.name?.ar ?? row.name?.en ?? '',
          nameEn: row.name?.en ?? row.name?.ar ?? '',
          actors: row.actors ?? [],
        }));
    },
    /**
     * admin_record_refusal (0215) takes p_part_id, p_reason_code and p_note. It
     * used to take free text as p_reason; sending that name now is PGRST202 and
     * the panel recorded nothing while showing a generic failure.
     */
    async record(partId: string, reasonCode: string, note: string): Promise<RefusalResult> {
      const { error } = await client.rpc('admin_record_refusal', {
        p_part_id: partId,
        p_reason_code: reasonCode,
        p_note: note.trim() === '' ? null : note.trim(),
      });
      return error ? { ok: false, reason: refusalFailureFor(error) } : { ok: true };
    },
    async readRow(orderId: string): Promise<AdminOrderRow | null> {
      const { data, error } = await client.rpc('admin_order_row', { p_order_id: orderId });
      return error ? null : parseOrderRow(data);
    },
  };
}
