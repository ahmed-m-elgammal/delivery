import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parsePolicy,
  parseRefusals,
  refusalFailureFor,
  type RefusalFailure,
  type RefusalPolicy,
  type RefusalRow,
} from '../domain/refusals.ts';

/** One RPC per action, on the admin's own session. The server decides who may. */
export function createRefusalsRepository(client: SupabaseClient) {
  return {
    async list(from: string, to: string): Promise<RefusalRow[]> {
      const { data, error } = await client.rpc('admin_refusals_list', {
        p_from: from || null,
        p_to: to || null,
      });
      if (error) throw new Error(refusalFailureFor(error));
      return parseRefusals(data);
    },
    async policy(): Promise<RefusalPolicy> {
      const { data, error } = await client.rpc('admin_refusal_policy');
      if (error) throw new Error(refusalFailureFor(error));
      return parsePolicy(data);
    },
    async setPayer(
      reason: string,
      costLine: string,
      itemClass: string,
      payer: string | null,
    ): Promise<RefusalPolicy> {
      const { data, error } = await client.rpc('admin_set_refusal_payer', {
        p_reason: reason || null,
        p_cost_line: costLine,
        p_item_class: itemClass,
        p_payer: payer,
      });
      if (error) throw new Error(refusalFailureFor(error));
      return parsePolicy(data);
    },
    async changeOutcome(
      partId: string,
      reason: string,
      payerFee: string,
      payerFood: string,
      note: string,
    ): Promise<void> {
      const { error } = await client.rpc('admin_change_outcome', {
        p_part_id: partId,
        p_reason_code: reason,
        p_payer_fee: payerFee || null,
        p_payer_food: payerFood || null,
        p_note: note || null,
      });
      if (error) throw new Error(refusalFailureFor(error));
    },
    /**
     * The parts of the order an admin named by its code, so a refusal can be
     * recorded from this screen. admin_orders_search matches the code (0136);
     * order_parts is read through the admin's own policy.
     */
    async partsOfOrder(orderCode: string): Promise<Array<{ id: string; vendorName: string; statusCode: string }>> {
      const code = orderCode.trim();
      if (code === '') return [];
      const { data, error } = await client.rpc('admin_orders_search', {
        p_query: code,
        p_cursor: null,
        p_size: 5,
      });
      if (error) throw new Error(refusalFailureFor(error));
      const rows = (data as { rows?: Array<{ id?: string }> } | null)?.rows ?? [];
      const orderId = rows.find((row) => typeof row.id === 'string')?.id;
      if (!orderId) return [];
      const parts = await client
        .from('order_parts')
        .select('id, status_code, vendors(name)')
        .eq('order_id', orderId)
        .order('accepted_at', { ascending: true })
        .order('id', { ascending: true });
      if (parts.error) throw new Error(refusalFailureFor(parts.error));
      return ((parts.data ?? []) as Array<{
        id: string;
        status_code: string;
        vendors: { name?: { ar?: string; en?: string } } | Array<{ name?: { ar?: string; en?: string } }> | null;
      }>).map((row) => {
        const vendor = Array.isArray(row.vendors) ? row.vendors[0] : row.vendors;
        return {
          id: row.id,
          vendorName: vendor?.name?.en ?? vendor?.name?.ar ?? '',
          statusCode: row.status_code,
        };
      });
    },
    async record(partId: string, reasonCode: string, note: string): Promise<void> {
      const { error } = await client.rpc('admin_record_refusal', {
        p_part_id: partId,
        p_reason_code: reasonCode,
        p_note: note.trim() === '' ? null : note.trim(),
      });
      if (error) throw new Error(refusalFailureFor(error));
    },
    async waive(customerId: string, amount: number, note: string): Promise<void> {
      const { error } = await client.rpc('admin_waive_customer', {
        p_customer: customerId,
        p_amount: amount,
        p_note: note || null,
      });
      if (error) throw new Error(refusalFailureFor(error));
    },
  };
}

export type RefusalsRepository = ReturnType<typeof createRefusalsRepository>;
export type { RefusalFailure };
