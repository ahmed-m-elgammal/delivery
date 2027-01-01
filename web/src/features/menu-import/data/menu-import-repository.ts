import type { SupabaseClient } from '@supabase/supabase-js';
import { actingStoreId } from '../../session/data/acting-store.ts';
import type { ImportProduct } from '../domain/importRows.ts';
import { itemKeys, planSubmission, type LocalizedText } from '../domain/proposals.ts';
import { isPhotoKeyForShop } from '../domain/photoRef.ts';
import {
  planNameUpdates,
  type LiveNameItem,
  type NameSheetRow,
  type NameUpdatePlan,
} from '../domain/nameUpdates.ts';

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

export interface NameUpdateResult {
  /** Updates queued for approval. */
  sent: number;
  /** The plan the write was made from, so the screen can say what was refused. */
  plan: NameUpdatePlan;
}

export interface MenuImportRepository {
  /** Queue the checked items for approval. All or nothing: one request, so a failure writes none. */
  submit(products: ImportProduct[]): Promise<SubmitResult>;
  /** Classify a name sheet against the shop's live items. Reads only; writes nothing. */
  planNameUpdates(rows: NameSheetRow[], replaceExisting: boolean): Promise<NameUpdatePlan>;
  /** Queue one pending name edit per matched row. All or nothing, like submit. */
  submitNameUpdates(rows: NameSheetRow[], replaceExisting: boolean): Promise<NameUpdateResult>;
}

interface NamedRow {
  name?: LocalizedText | null;
  category?: LocalizedText | null;
}
interface LiveRow {
  name: LocalizedText | null;
  categories: { name: LocalizedText | null } | { name: LocalizedText | null }[] | null;
}
interface LiveItemRow {
  id: string;
  name: LocalizedText | null;
}
interface PendingRow {
  item_id?: string | null;
}

/**
 * One page size for every read that can be longer than a screen: PostgREST
 * answers a bare select with at most the project's max-rows, which is 1000 by
 * default, and this shop has 4,147 items. attach-gateway.ts pages the same
 * table the same way for the same reason. A read that stops at the cap would
 * classify the items past it as absent - no match on an update, or a duplicate
 * on a create - so every such read here goes through this loop.
 */
const PAGE = 1000;

type PageResult = { data: unknown; error: unknown };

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
  /** The signed-in user and the one store this sheet belongs to, or a coded refusal. */
  async function resolveVendor(): Promise<{ userId: string; vendorId: string }> {
    const { data: sessionData } = await client.auth.getSession();
    const userId = sessionData.session?.user.id;
    if (!userId) throw new ImportWriteError('noSession');

    const staff = await client.from('vendor_staff').select('vendor_id').eq('user_id', userId);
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
    return { userId, vendorId };
  }

  /** Every page of one query, in the query's own order. */
  async function pages<T>(query: (from: number, to: number) => PromiseLike<PageResult>): Promise<T[]> {
    const all: T[] = [];
    for (let from = 0; ; from += PAGE) {
      const { data, error } = await query(from, from + PAGE - 1);
      if (error) throw new ImportWriteError('failed');
      const rows = (data ?? []) as T[];
      all.push(...rows);
      // the stop condition trusts the server's max-rows to be at least PAGE:
      // the loop ends on a short page, so a lower cap would truncate the shop
      // silently instead of failing. That setting cannot be read from here.
      if (rows.length < PAGE) break;
    }
    return all;
  }

  /** The shop's live items and the items already waiting for approval. Reads only. */
  async function nameState(vendorId: string): Promise<{ items: LiveNameItem[]; pendingItemIds: string[] }> {
    const live = await pages<LiveItemRow>((from, to) =>
      client
        .from('items')
        .select('id, name')
        .eq('vendor_id', vendorId)
        .is('deleted_at', null)
        .order('sort_order', { ascending: true })
        .order('id', { ascending: true })
        .range(from, to),
    );
    const items = live.map((row) => ({ id: row.id, name: row.name }));
    const pending = await pages<PendingRow>((from, to) =>
      client
        .from('item_edits')
        .select('item_id')
        .eq('vendor_id', vendorId)
        .eq('status', 'pending')
        .order('id', { ascending: true })
        .range(from, to),
    );
    const pendingItemIds = pending
      .map((row) => row.item_id)
      .filter((id): id is string => typeof id === 'string' && id !== '');
    return { items, pendingItemIds };
  }

  async function plan(rows: NameSheetRow[], replaceExisting: boolean): Promise<NameUpdatePlan> {
    const { vendorId } = await resolveVendor();
    const state = await nameState(vendorId);
    return planNameUpdates({ rows, ...state, replaceExisting });
  }

  return {
    async submit(products) {
      const { userId, vendorId } = await resolveVendor();

      // both reads are paged: the key set is the only thing that stops a create
      // row duplicating a live item, and a read that stopped at the project's
      // max-rows would miss everything past the cap and send it again
      const existing = new Set<string>();
      const pending = await pages<{ proposed: NamedRow }>((from, to) =>
        client
          .from('item_edits')
          .select('proposed')
          .eq('vendor_id', vendorId)
          .eq('status', 'pending')
          .order('id', { ascending: true })
          .range(from, to),
      );
      for (const row of pending) {
        for (const key of itemKeys(row.proposed?.name ?? {}, row.proposed?.category ?? {})) existing.add(key);
      }
      const live = await pages<LiveRow>((from, to) =>
        client
          .from('items')
          .select('name, categories(name)')
          .eq('vendor_id', vendorId)
          .is('deleted_at', null)
          .order('sort_order', { ascending: true })
          .order('id', { ascending: true })
          .range(from, to),
      );
      for (const row of live) {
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

    planNameUpdates: plan,

    async submitNameUpdates(rows, replaceExisting) {
      const { userId, vendorId } = await resolveVendor();
      const state = await nameState(vendorId);
      // planned again against what the shop looks like now, so a sheet checked
      // an hour ago cannot queue an update onto an item that has moved or been
      // queued since. What lands is what the fresh state allows.
      const plan = planNameUpdates({ rows, ...state, replaceExisting });
      if (plan.targets.length === 0) return { sent: 0, plan };
      const edits = plan.targets.map((target) => ({
        vendor_id: vendorId,
        item_id: target.itemId,
        proposed: target.proposed,
        status: 'pending',
        submitted_by: userId,
      }));
      // one bulk insert is one statement: it lands whole or not at all. The
      // unique index on one pending edit per item (0052) is why a row for an
      // item already queued is classified out above rather than left to fail
      // the whole insert.
      const inserted = await client.from('item_edits').insert(edits);
      if (inserted.error) throw new ImportWriteError('failed');
      return { sent: edits.length, plan };
    },
  };
}

/**
 * Demo build, no backend: records the count locally and writes nothing. There is
 * no shop to match a name sheet against, so every row comes back as no match -
 * the screen then says so instead of pretending an update happened.
 */
export const localMenuImportRepository: MenuImportRepository = {
  async submit(products) {
    return { sent: products.length, alreadyThere: 0 };
  },
  async planNameUpdates(rows) {
    return planNameUpdates({ rows, items: [], pendingItemIds: [] });
  },
  async submitNameUpdates(rows) {
    return { sent: 0, plan: planNameUpdates({ rows, items: [], pendingItemIds: [] }) };
  },
};
