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
