import type { SupabaseClient } from '@supabase/supabase-js';
import {
  MENU_PAGE_SIZE,
  parseMenuRow,
  type MenuCategory,
  type MenuCursor,
  type MenuItem,
  type MenuRow,
  type ItemEdit,
  itemEditProposal,
} from '../domain/menu.ts';
import {
  parseItemOptionGroups,
  type ItemOptionGroup,
  type ItemOptionGroupRow,
} from '../domain/itemOptions.ts';
import { parsePendingRow, type PendingEditRow, type PendingRow } from '../../menu-board/domain/grid.ts';

export type MenuFailure =
  | 'noSession'
  | 'notAllowed'
  | 'alreadyPending'
  | 'nameTaken'
  | 'gone'
  | 'invalid'
  | 'stale'
  | 'failed';

export class MenuError extends Error {
  readonly code: MenuFailure;
  constructor(code: MenuFailure) {
    super(code);
    this.code = code;
  }
}

/**
 * A section removal's refusals (0336). They are their own class because one of
 * them carries a number: a section that still holds items is refused with the
 * count, and the vendor's next step ("move 3 items out") depends on it.
 */
export class SectionRemovalError extends Error {
  readonly code: 'hasItems' | 'notAllowed' | 'alreadyPending' | 'gone' | 'failed';
  /** How many items are still in the section, when that is what refused it. */
  readonly itemCount: number;
  constructor(code: SectionRemovalError['code'], itemCount = 0) {
    super(code);
    this.code = code;
    this.itemCount = itemCount;
  }
}

export interface MenuQuery {
  vendorId: string;
  categoryId: string | null;
  query: string;
  cursor: MenuCursor | null;
  /** Rows to ask for; the server caps it at 50. Defaults to one price-grid page. */
  limit?: number;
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
  /**
   * The item's own picture, live at once like the vendor's logo (0194): a
   * picture is not a price, so it never waits for an admin. A null key takes it
   * away and the customer app draws the placeholder.
   */
  setItemPhoto(itemId: string, key: string | null): Promise<string>;
  /** Queues a rename, category move or removal for admin approval. Removal is an archive. */
  submitItemEdit(vendorId: string, edit: ItemEdit): Promise<void>;
  /**
   * Queues a rename of a whole catalog (0320). It is its own door and its own
   * table: a catalog rename queued in item_edits would be read as a new item.
   */
  submitCategoryRename(categoryId: string, name: { ar: string; en: string }): Promise<void>;
  /**
   * Queues a request to remove one of this vendor's own empty catalogs (0336).
   * A section that still holds items is refused, and the refusal carries the
   * count, so the screen can say how many the vendor has to deal with first.
   */
  requestSectionRemoval(categoryId: string): Promise<void>;
  /** The item's choices as they are live now, in the order the vendor put them in. */
  itemOptions(itemId: string): Promise<ItemOptionGroup[]>;
  /**
   * Queues a whole group set for admin approval, through the vendor's door
   * (0171/0172). `expected` is the set the form was built from: the door refuses
   * when the item's live choices no longer match it.
   */
  submitItemOptions(
    itemId: string,
    groups: Array<Record<string, unknown>>,
    expected: Array<Record<string, unknown>>,
  ): Promise<void>;
  /** What the last proposal about this item's choices came to, as the vendor can see it. */
  optionsEditState(itemId: string): Promise<'none' | 'pending' | 'rejected'>;
  /**
   * New items this vendor queued for approval and that have no item yet. The
   * grid shows each in the catalog its proposal names, marked as waiting, so a
   * vendor sees what they just added without waiting for the admin.
   */
  pendingNewItems(vendorId: string): Promise<PendingRow[]>;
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
 * The picture door's refusals (0194): P0001 with 'vendor_item_photo:<code>', so
 * the code in the message is what the screen localizes.
 */
function photoFailureFor(message: string | undefined): MenuError {
  const code = (message ?? '').split(':')[1]?.trim();
  if (code === 'not_signed_in') return new MenuError('noSession');
  if (code === 'not_your_item') return new MenuError('notAllowed');
  if (code === 'item_not_found') return new MenuError('gone');
  if (code === 'invalid_key') return new MenuError('invalid');
  return new MenuError('failed');
}

/**
 * The catalog rename door's refusals (0320): one errcode for the shapes it
 * refuses, with the reason in the message, so the form can word it.
 */
function categoryFailureFor(error: { code?: string; message?: string }): MenuError {
  if (error.code === '42501') return new MenuError('notAllowed');
  const message = error.message ?? '';
  if (message.includes('already_pending')) return new MenuError('alreadyPending');
  if (message.includes('blank_name') || message.includes('invalid_name')) return new MenuError('invalid');
  // the door's refusals are one family of P0001 messages, so the reason is in the
  // message and not in the errcode (0320)
  if (message.includes('not_allowed')) return new MenuError('notAllowed');
  if (message.includes('name_taken')) return new MenuError('nameTaken');
  if (message.includes('not_found')) return new MenuError('gone');
  return new MenuError('failed');
}

/**
 * The removal door's refusals (0336): 42501 for another shop's section, P0002
 * for one that is already gone, and P0001 with the reason in the message. The
 * count of a section that still holds items is read out of that message.
 */
function sectionRemovalFailureFor(error: { code?: string; message?: string }): SectionRemovalError {
  if (error.code === '42501') return new SectionRemovalError('notAllowed');
  if (error.code === 'P0002') return new SectionRemovalError('gone');
  // two clicks racing the door: the second insert meets the one-pending-per-
  // section index before the function's own check can answer
  if (error.code === '23505') return new SectionRemovalError('alreadyPending');
  const message = error.message ?? '';
  const hasItems = /section_removal:has_items:(\d+)/.exec(message);
  if (hasItems) return new SectionRemovalError('hasItems', Number(hasItems[1]));
  if (message.includes('already_pending')) return new SectionRemovalError('alreadyPending');
  return new SectionRemovalError('failed');
}

/**
 * The choices door's refusals: 0171 raises one errcode for every shape it
 * refuses and says which in the message, so the message is what tells a second
 * pending row (which the vendor can do nothing about until the admin decides)
 * from a malformed proposal (which the form should have caught).
 */
function optionsFailureFor(error: { code?: string; message?: string }): MenuError {
  if (error.code === '42501') return new MenuError('notAllowed');
  if (error.code === '23505') return new MenuError('alreadyPending');
  const message = error.message ?? '';
  if (message.includes('already_pending')) return new MenuError('alreadyPending');
  if (message.includes('not_allowed')) return new MenuError('notAllowed');
  // the item left the menu while the sheet was open: retrying cannot help
  if (message.includes('item_not_found')) return new MenuError('gone');
  // the shape the form should have caught: the vendor has fields to fix
  if (message.includes('invalid_groups') || message.includes('invalid_bounds')) return new MenuError('invalid');
  // the choices moved while the form was open (0172)
  if (message.includes('stale')) return new MenuError('stale');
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

    async page({ vendorId, categoryId, query, cursor, limit }) {
      const { data, error } = await client.rpc('vendor_menu_page', {
        p_vendor_id: vendorId,
        p_category_id: categoryId,
        p_query: query.trim() === '' ? null : query,
        p_after_sort: cursor?.sort ?? null,
        p_after_id: cursor?.id ?? null,
        p_limit: limit ?? MENU_PAGE_SIZE,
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

    async setItemPhoto(itemId, key) {
      // the only writer of items.image_key: a policy limits rows, not columns,
      // so the vendor's own door is this function and not an update (0189, 0194)
      const { data, error } = await client.rpc('set_item_photo', {
        p_item_id: itemId,
        p_key: key,
      });
      if (error) throw photoFailureFor(error.message);
      return text(data);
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

    async itemOptions(itemId) {
      // the shape the customer app reads (catalog_gateway), so the editor opens
      // on the same groups a customer would be offered
      const { data, error } = await client
        .from('items')
        .select(
          'id, item_option_groups(sort_order, option_groups(name, kind, min_select, max_select, ' +
            'options(name, price, is_available, sort_order)))',
        )
        .eq('id', itemId)
        .maybeSingle();
      if (error) throw failureFor(error);
      const row = data as { item_option_groups?: ItemOptionGroupRow[] | null } | null;
      return parseItemOptionGroups(row?.item_option_groups ?? []);
    },

    async optionsEditState(itemId) {
      // the vendor reads their own rows (the item_edits policy is vendor-scoped);
      // only the newest row that carried choices is the one to speak about
      const { data, error } = await client
        .from('item_edits')
        .select('status, proposed, submitted_at')
        .eq('item_id', itemId)
        .order('submitted_at', { ascending: false })
        .limit(5);
      if (error) throw failureFor(error);
      const rows = (data ?? []) as Array<{ status?: unknown; proposed?: unknown }>;
      const choices = rows.find(
        (row) =>
          typeof row.proposed === 'object' &&
          row.proposed !== null &&
          'option_groups' in (row.proposed as Record<string, unknown>),
      );
      if (!choices) return 'none';
      if (choices.status === 'rejected') return 'rejected';
      if (choices.status === 'pending') return 'pending';
      return 'none';
    },

    async submitCategoryRename(categoryId, name) {
      const { error } = await client.rpc('submit_category_rename', {
        p_category_id: categoryId,
        p_name: { ar: name.ar, en: name.en },
      });
      if (error) throw categoryFailureFor(error);
    },

    async requestSectionRemoval(categoryId) {
      const { error } = await client.rpc('request_section_removal', {
        p_category_id: categoryId,
      });
      if (error) throw sectionRemovalFailureFor(error);
    },

    async pendingNewItems(vendorId) {
      // the same rows the import reads for its duplicate guard: the vendor's own
      // pending proposals, filtered to the ones that create an item
      const { data, error } = await client
        .from('item_edits')
        .select('id, proposed, submitted_at')
        .eq('vendor_id', vendorId)
        .eq('status', 'pending')
        .is('item_id', null)
        .order('submitted_at', { ascending: true });
      if (error) throw failureFor(error);
      return ((data ?? []) as PendingEditRow[]).map(parsePendingRow);
    },

    async submitItemOptions(itemId, groups, expected) {
      // the vendor's door, not an insert: the policy cannot read inside
      // `proposed`, so 0171 checks the shape before the row is queued
      const { error } = await client.rpc('submit_item_options_edit', {
        p_item_id: itemId,
        p_groups: groups,
        p_expected: expected,
      });
      if (error) throw optionsFailureFor(error);
    },
  };
}
