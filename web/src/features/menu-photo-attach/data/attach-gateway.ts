// The browser's side of the bulk photo attach: read this shop's items and
// categories, ask the gateway whether a picture is really in the bucket, and
// write one key onto one item.
//
// The write is set_item_photo (0195), the same door the item sheet uses, so the
// rules are the same ones: only this shop's staff, only a key the gateway could
// have written for this shop, and live at once because a picture is not a price.
// Nothing here creates an item, renames one, or touches a price.
import type { SupabaseClient } from '@supabase/supabase-js';
import type { ShopCategory, ShopItem } from '../domain/attachRows';

export type AttachFailure =
  | 'noSession'
  | 'notAllowed'
  | 'gone'
  | 'invalid'
  | 'unreadable'
  | 'itemsUnreadable'
  | 'failed';

export class AttachError extends Error {
  readonly code: AttachFailure;
  /** The server's own words, kept for the console and for whoever reads a report. */
  readonly detail?: string;
  constructor(code: AttachFailure, detail?: string) {
    super(detail ? `${code}: ${detail}` : code);
    this.code = code;
    this.detail = detail;
  }
}

/** PostgREST answers at most this many rows in one read; the screen asks for pages. */
const PAGE = 1000;

export interface PhotoAttachGateway {
  /**
   * The shop this gateway writes into, when the build has no session to ask
   * (the demo build). A configured build leaves it null and the screen uses the
   * store the dashboard is acting for.
   */
  shopId?: string;
  /** Every live item of the shop, with the picture it holds now. */
  items(vendorId: string): Promise<ShopItem[]>;
  categories(vendorId: string): Promise<ShopCategory[]>;
  /**
   * Whether the bucket really holds this key. The worker is its only writer, so
   * it is the only thing that can answer. 'error' is its own answer: a spent
   * session or a throttled read must not look like a missing picture, or a run
   * over thousands of rows would report every remaining row as absent.
   */
  checkKey(key: string): Promise<'present' | 'absent' | 'error'>;
  /** Points one item at one key and answers the key the server stored. */
  setPhoto(itemId: string, key: string): Promise<string>;
  /**
   * A map file the demo build can load without a file picker, carrying one row
   * for each way this screen can refuse. Absent in a configured build.
   */
  sampleMap?(): Promise<{ name: string; text: string }>;
}

/** The database's own refusals, as the screen's codes (AGENTS.md rule 2). */
const BY_MESSAGE: Record<string, AttachFailure> = {
  'vendor_item_photo:not_signed_in': 'noSession',
  'vendor_item_photo:item_not_found': 'gone',
  'vendor_item_photo:not_your_item': 'notAllowed',
  'vendor_item_photo:invalid_key': 'invalid',
};

function failureOf(message: string | undefined): AttachFailure {
  if (!message) return 'failed';
  for (const [needle, code] of Object.entries(BY_MESSAGE)) {
    if (message.includes(needle)) return code;
  }
  return 'failed';
}

export function createSupabasePhotoAttachGateway(
  client: SupabaseClient,
  checkKey: (key: string) => Promise<'present' | 'absent' | 'error'>,
): PhotoAttachGateway {
  return {
    async items(vendorId) {
      const all: ShopItem[] = [];
      for (let from = 0; ; from += PAGE) {
        const { data, error } = await client
          .from('items')
          // `name` is one two-language object ({"ar", "en"}), not two columns.
          // Asking for name_en/name_ar is refused by the server (42703), and a
          // refused read must never be read as an empty shop.
          .select('id,name,category_id,image_key')
          .eq('vendor_id', vendorId)
          .is('deleted_at', null)
          .order('sort_order', { ascending: true })
          .order('id', { ascending: true })
          .range(from, from + PAGE - 1);
        if (error) throw new AttachError('itemsUnreadable', error.message);
        const rows = (data ?? []) as {
          id: string;
          name: { ar?: string | null; en?: string | null } | null;
          category_id: string | null;
          image_key: string | null;
        }[];
        for (const row of rows) {
          all.push({
            id: row.id,
            nameEn: row.name?.en ?? '',
            nameAr: row.name?.ar ?? '',
            categoryId: row.category_id,
            imageKey: row.image_key ?? '',
          });
        }
        if (rows.length < PAGE) break;
      }
      return all;
    },

    async categories(vendorId) {
      const { data, error } = await client
        .from('categories')
        .select('id,name')
        .eq('vendor_id', vendorId)
        .order('sort_order', { ascending: true });
      if (error) throw new AttachError('itemsUnreadable', error.message);
      return ((data ?? []) as { id: string; name: { ar?: string | null; en?: string | null } | null }[]).map(
        (row) => ({
          id: row.id,
          nameEn: row.name?.en ?? '',
          nameAr: row.name?.ar ?? '',
        }),
      );
    },

    async checkKey(key) {
      return checkKey(key);
    },

    async setPhoto(itemId, key) {
      const { data, error } = await client.rpc('set_item_photo', { p_item_id: itemId, p_key: key });
      if (error) throw new AttachError(failureOf(error.message));
      return (data as string | null) ?? key;
    },
  };
}
