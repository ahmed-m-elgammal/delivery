import type { SupabaseClient } from '@supabase/supabase-js';
import {
  MENU_PAGE_SIZE,
  parseMenuRow,
  type MenuCategory,
  type MenuCursor,
  type MenuItem,
  type MenuRow,
  type PriceEdit,
  type ItemEdit,
  itemEditProposal,
} from '../domain/menu.ts';

export type MenuFailure = 'noSession' | 'notAllowed' | 'alreadyPending' | 'failed';

export class MenuError extends Error {
  readonly code: MenuFailure;
  constructor(code: MenuFailure) {
    super(code);
    this.code = code;
  }
}

export interface MenuQuery {
  vendorId: string;
  categoryId: string | null;
  query: string;
  cursor: MenuCursor | null;
}

export interface MenuPageResult {
  items: MenuItem[];
  total: number;
}

export interface MenuRepository {
  categories(vendorId: string): Promise<MenuCategory[]>;
  page(query: MenuQuery): Promise<MenuPageResult>;
  /** The in-stock switch. Live at once: running out is not a menu change. */
  setAvailability(itemId: string, available: boolean): Promise<void>;
  /** Queues price changes for admin approval, one pending row per item, all or nothing. */
  submitPriceEdits(vendorId: string, edits: PriceEdit[]): Promise<void>;
  /** Queues a rename, category move or removal for admin approval. Removal is an archive. */
  submitItemEdit(vendorId: string, edit: ItemEdit): Promise<void>;
}

interface CategoryRow {
  id: string;
  name: { ar?: unknown; en?: unknown } | null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

/** Postgres errors from the menu functions: 42501 is a refusal, 23505 a second pending edit. */
function failureFor(error: { code?: string }): MenuError {
  if (error.code === '42501') return new MenuError('notAllowed');
  if (error.code === '23505') return new MenuError('alreadyPending');
  return new MenuError('failed');
}

/**
 * Runs on the signed-in vendor's own session. Reads go through
 * vendor_menu_page (checks the caller belongs to the vendor), the stock switch
 * is set_item_availability, and price changes are pending item_edits rows the
 * vendor may insert for their own items (0031). A live price is never written
 * from here: only an admin approving the row changes it (0052).
 */
export function createSupabaseMenuRepository(client: SupabaseClient): MenuRepository {
  return {
    async categories(vendorId) {
      const { data, error } = await client
        .from('categories')
        .select('id, name')
        .eq('vendor_id', vendorId)
        .eq('is_active', true)
        .order('sort_order')
        .order('id');
      if (error) throw failureFor(error);
      return ((data ?? []) as CategoryRow[]).map((row) => ({
        id: row.id,
        nameAr: text(row.name?.ar),
        nameEn: text(row.name?.en),
      }));
    },

    async page({ vendorId, categoryId, query, cursor }) {
      const { data, error } = await client.rpc('vendor_menu_page', {
        p_vendor_id: vendorId,
        p_category_id: categoryId,
        p_query: query.trim() === '' ? null : query,
        p_after_sort: cursor?.sort ?? null,
        p_after_id: cursor?.id ?? null,
        p_limit: MENU_PAGE_SIZE,
      });
      if (error) throw failureFor(error);
      const rows = (data ?? []) as Array<MenuRow & { total: number | string }>;
      return { items: rows.map(parseMenuRow), total: Number(rows[0]?.total ?? 0) };
    },

    async setAvailability(itemId, available) {
      const { error } = await client.rpc('set_item_availability', {
        p_item_id: itemId,
        p_available: available,
      });
      if (error) throw failureFor(error);
    },

    async submitPriceEdits(vendorId, edits) {
      if (edits.length === 0) return;
      const { data: sessionData } = await client.auth.getSession();
      const userId = sessionData.session?.user.id;
      if (!userId) throw new MenuError('noSession');
      const rows = edits.map((edit) => ({
        vendor_id: vendorId,
        item_id: edit.itemId,
        proposed: { variants: edit.variants },
        status: 'pending',
        submitted_by: userId,
      }));
      // one bulk insert is one statement: it lands whole or not at all
      const { error } = await client.from('item_edits').insert(rows);
      if (error) throw failureFor(error);
    },

    async submitItemEdit(vendorId, edit) {
      const { data: sessionData } = await client.auth.getSession();
      const userId = sessionData.session?.user.id;
      if (!userId) throw new MenuError('noSession');
      const { error } = await client.from('item_edits').insert({
        vendor_id: vendorId,
        item_id: edit.itemId,
        proposed: itemEditProposal(edit),
        status: 'pending',
        submitted_by: userId,
      });
      if (error) throw failureFor(error);
    },
  };
}
