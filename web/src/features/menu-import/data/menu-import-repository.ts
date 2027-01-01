import type { SupabaseClient } from '@supabase/supabase-js';
import { actingStoreId } from '../../session/data/acting-store.ts';
import type { ImportProduct } from '../domain/importRows.ts';
import { itemKeys, planSubmission, type LocalizedText } from '../domain/proposals.ts';
import { isPhotoKeyForShop } from '../domain/photoRef.ts';

export type ImportWriteFailure =
  | 'noSession'
  | 'noVendor'
  | 'chooseStore'
  | 'notYourStore'
  /** A picture in the sheet is not a photo this shop stores, so nothing was sent. */
  | 'photoNotOurs'
  | 'failed';

export class ImportWriteError extends Error {
  readonly code: ImportWriteFailure;
  constructor(code: ImportWriteFailure) {
    super(code);
    this.code = code;
  }
}

export interface SubmitResult {
  /** Items queued for approval. */
  sent: number;
  /** Items left out because they are already queued or live. */
  alreadyThere: number;
}

export interface MenuImportRepository {
  /** Queue the checked items for approval. All or nothing: one request, so a failure writes none. */
  submit(products: ImportProduct[]): Promise<SubmitResult>;
}

interface NamedRow {
  name?: LocalizedText | null;
  category?: LocalizedText | null;
}
interface LiveRow {
  name: LocalizedText | null;
  categories: { name: LocalizedText | null } | { name: LocalizedText | null }[] | null;
}

/**
 * Runs on the vendor's own session. Row level security is the gate: the vendor
 * sees only their own staff row, their own queue and the live menu, and may
 * insert only pending rows for their own vendor (migration 0031). The staff
 * row is also filtered by user id, and the menu the sheet is queued on is the
 * store the dashboard is acting for: a login that covers two stores is not
 * refused here, because the session has already asked which one (see
 * features/session/data/acting-store.ts). Naming none is still a refusal, never
 * a guess at the oldest membership.
 */
export function createSupabaseMenuImportRepository(client: SupabaseClient): MenuImportRepository {
  return {
    async submit(products) {
      const { data: sessionData } = await client.auth.getSession();
      const userId = sessionData.session?.user.id;
      if (!userId) throw new ImportWriteError('noSession');

      const staff = await client
        .from('vendor_staff')
        .select('vendor_id')
        .eq('user_id', userId);
      if (staff.error) throw new ImportWriteError('failed');
      const vendorIds = [
        ...new Set(
          ((staff.data ?? []) as { vendor_id?: string | null }[])
            .map((row) => row.vendor_id)
            .filter((id): id is string => !!id),
        ),
      ];
      if (vendorIds.length === 0) throw new ImportWriteError('noVendor');
      // the store the screens are showing, and only one this login is staff of.
      // Nothing chosen and more than one possible is a question, never a guess.
      const vendorId = actingStoreId() ?? (vendorIds.length === 1 ? vendorIds[0] : null);
      if (vendorId === null) throw new ImportWriteError('chooseStore');
      if (!vendorIds.includes(vendorId)) throw new ImportWriteError('notYourStore');

      const existing = new Set<string>();
      const pending = await client
        .from('item_edits')
        .select('proposed')
        .eq('vendor_id', vendorId)
        .eq('status', 'pending');
      if (pending.error) throw new ImportWriteError('failed');
      for (const row of (pending.data ?? []) as { proposed: NamedRow }[]) {
        for (const key of itemKeys(row.proposed?.name ?? {}, row.proposed?.category ?? {})) existing.add(key);
      }
      const live = await client
        .from('items')
        .select('name, categories(name)')
        .eq('vendor_id', vendorId)
        .is('deleted_at', null);
      if (live.error) throw new ImportWriteError('failed');
      for (const row of (live.data ?? []) as unknown as LiveRow[]) {
        const category = Array.isArray(row.categories) ? row.categories[0] : row.categories;
        for (const key of itemKeys(row.name ?? {}, category?.name ?? {})) existing.add(key);
      }

      const plan = planSubmission(products, existing);
      if (plan.toSend.length === 0) return { sent: 0, alreadyThere: plan.alreadyThere };
      // the last gate before the insert: approve_item_edit accepts only a photo
      // key in this shop's own folder (0373, 0168), so a row carrying anything
      // else is refused once, here, instead of failing at approval with the
      // vendor watching a queue that never drains. The screen checks the same
      // rule; this one cannot be skipped by another caller.
      const strayPhoto = plan.toSend.some(
        (proposed) => proposed.photo_ref !== null && !isPhotoKeyForShop(proposed.photo_ref, vendorId),
      );
      if (strayPhoto) throw new ImportWriteError('photoNotOurs');
      const rows = plan.toSend.map((proposed) => ({
        vendor_id: vendorId,
        item_id: null,
        proposed,
        status: 'pending',
        submitted_by: userId,
      }));
      // one bulk insert is one statement: it lands whole or not at all
      const inserted = await client.from('item_edits').insert(rows);
      if (inserted.error) throw new ImportWriteError('failed');
      return { sent: rows.length, alreadyThere: plan.alreadyThere };
    },
  };
}

/** Demo build, no backend: records the count locally and writes nothing. */
export const localMenuImportRepository: MenuImportRepository = {
  async submit(products) {
    return { sent: products.length, alreadyThere: 0 };
  },
};
