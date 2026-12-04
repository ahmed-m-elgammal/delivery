import type { SupabaseClient } from '@supabase/supabase-js';
import { ApprovalError, failureFor, parseEdit, type PendingEdit, type PendingEditRow } from '../domain/approvals.ts';

export interface MenuApprovalsRepository {
  listPending(): Promise<PendingEdit[]>;
  approve(editId: string): Promise<void>;
  reject(editId: string): Promise<void>;
}

/**
 * Runs on the signed-in admin's own session. Reading the queue is allowed by
 * the item_edits policy; approving and rejecting are the admin-only functions
 * from migration 0032, so a non-admin gets a 42501 back, not a result.
 */
export function createSupabaseMenuApprovalsRepository(client: SupabaseClient): MenuApprovalsRepository {
  return {
    async listPending() {
      const { data, error } = await client
        .from('item_edits')
        .select('id, item_id, proposed, submitted_at, vendors(name), items(name, item_variants(id, label, price))')
        .eq('status', 'pending')
        .order('submitted_at', { ascending: true });
      if (error) throw new ApprovalError(failureFor(error));
      return ((data ?? []) as unknown as PendingEditRow[]).map(parseEdit);
    },
    async approve(editId) {
      const { error } = await client.rpc('approve_item_edit', { p_edit_id: editId });
      if (error) throw new ApprovalError(failureFor(error));
    },
    async reject(editId) {
      const { error } = await client.rpc('reject_item_edit', { p_edit_id: editId });
      if (error) throw new ApprovalError(failureFor(error));
    },
  };
}

/** Demo build, no backend: an empty queue. */
export const emptyMenuApprovalsRepository: MenuApprovalsRepository = {
  async listPending() {
    return [];
  },
  async approve() {},
  async reject() {},
};
