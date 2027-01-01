import type { SupabaseClient } from '@supabase/supabase-js';
import {
  ApprovalError,
  failureFor,
  parseEdit,
  proposedCategoryIds,
  type LocalizedText,
  type PendingEdit,
  type PendingEditRow,
} from '../domain/approvals.ts';
import { parseCatalogEdit, type CatalogEditRow } from '../domain/catalogEdits.ts';

/**
 * What a decision is about. The kind travels with the id because an item edit
 * and a catalog change (a rename, or a removal from 0336) are approved by
 * different functions, and a bare id says nothing about which table it came from.
 */
export interface ApprovalTarget {
  id: string;
  kind: PendingEdit['kind'];
}

export interface MenuApprovalsRepository {
  listPending(): Promise<PendingEdit[]>;
  approve(target: ApprovalTarget): Promise<void>;
  reject(target: ApprovalTarget): Promise<void>;
}

/**
 * Runs on the signed-in admin's own session. Reading the queue is allowed by
 * the item_edits policy; approving and rejecting are the admin-only functions
 * from migration 0032, so a non-admin gets a 42501 back, not a result.
 */
export function createSupabaseMenuApprovalsRepository(client: SupabaseClient): MenuApprovalsRepository {
  return {
    async listPending() {
      // Two reads, two tables: a row in item_edits with no item is a new item,
      // and a catalog rename is never queued there (0320).
      const [edits, catalogEdits] = await Promise.all([
        client
          .from('item_edits')
          .select('id, item_id, proposed, submitted_at, vendors(id, name), items(name, item_variants(id, label, price))')
          .eq('status', 'pending')
          .order('submitted_at', { ascending: true }),
        client
          .from('category_edits')
          .select('id, category_id, proposed, submitted_at, vendors(id, name), categories(name)')
          .eq('status', 'pending')
          .order('submitted_at', { ascending: true }),
      ]);
      if (edits.error) throw new ApprovalError(failureFor(edits.error));
      if (catalogEdits.error) throw new ApprovalError(failureFor(catalogEdits.error));
      const rows = (edits.data ?? []) as unknown as PendingEditRow[];
      const names = new Map<string, LocalizedText>();
      const ids = proposedCategoryIds(rows);
      if (ids.length > 0) {
        const { data: cats, error: catError } = await client.from('categories').select('id, name').in('id', ids);
        if (catError) throw new ApprovalError(failureFor(catError));
        for (const cat of (cats ?? []) as Array<{ id: string; name: LocalizedText | null }>) {
          names.set(cat.id, cat.name ?? {});
        }
      }
      const renames = ((catalogEdits.data ?? []) as unknown as CatalogEditRow[]).map(parseCatalogEdit);
      // the queue reads oldest first across both tables: one list, one order
      return [...rows.map((row) => parseEdit(row, names)), ...renames].sort((a, b) =>
        a.submittedAt.localeCompare(b.submittedAt),
      );
    },
    async approve({ id, kind }) {
      const { error } =
        kind === 'catalog' || kind === 'removal'
          ? await client.rpc('approve_category_edit', { p_edit_id: id })
          : await client.rpc('approve_item_edit', { p_edit_id: id });
      if (error) throw new ApprovalError(failureFor(error));
    },
    async reject({ id, kind }) {
      const { error } =
        kind === 'catalog' || kind === 'removal'
          ? await client.rpc('reject_category_edit', { p_edit_id: id })
          : await client.rpc('reject_item_edit', { p_edit_id: id });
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
