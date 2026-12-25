import type { SupabaseClient } from '@supabase/supabase-js';
import {
  LIBRARY_PAGE_SIZE,
  parseLibraryRow,
  parseSectionRow,
  type LibraryCursor,
  type LibraryProduct,
  type LibraryRow,
  type LibrarySection,
  type LibrarySectionRow,
} from '../domain/library.ts';

export type LibraryFailure =
  | 'notAllowed'
  | 'alreadyPending'
  | 'retired'
  | 'unknown'
  | 'priceBad'
  | 'failed';

export class LibraryError extends Error {
  readonly code: LibraryFailure;
  constructor(code: LibraryFailure) {
    super(code);
    this.code = code;
  }
}

export interface LibraryQuery {
  query: string;
  sectionId: string | null;
  cursor: LibraryCursor | null;
}

export interface LibraryPage {
  products: LibraryProduct[];
  /** A full page may have another one behind it; an empty or short page is the end. */
  more: boolean;
}

export interface LibraryRepository {
  /**
   * Whether this database has the library at all. A dashboard build carries the
   * screen to every environment it is deployed to, and a database that has not
   * had the migrations yet (production, until the library is rolled out there)
   * has no library_browse to answer. The entry is offered only where the answer
   * is yes, so a vendor is never shown a door that opens on an error.
   */
  probe(): Promise<boolean>;
  /** The shelves, in the order the import put them in. */
  sections(): Promise<LibrarySection[]>;
  page(query: LibraryQuery): Promise<LibraryPage>;
  /**
   * Sends one product into the shop's menu as a proposal for an admin. The code
   * and the price are the whole message: the name, the shelf and the picture
   * come from the library row on the server (0331).
   */
  add(vendorId: string, code: string, pricePiasters: number): Promise<void>;
}

/** 42501 is the refusal the library functions raise for a caller who is not a vendor or an admin. */
function failureFor(error: { code?: string }): LibraryError {
  return new LibraryError(error.code === '42501' ? 'notAllowed' : 'failed');
}

/**
 * PostgREST's answer for a function the database does not have: PGRST202, or a
 * 404 whose message names the function. Everything else - a session that has
 * expired, a network that dropped - is not the library's absence, and the entry
 * stays where it is.
 */
function missingFunction(error: { code?: string; message?: string }): boolean {
  // PGRST202 is the schema-cache miss; a bare 404 is the same answer from a
  // proxy in front of PostgREST
  if (error.code === 'PGRST202' || error.code === '404') return true;
  const message = error.message ?? '';
  return message.includes('Could not find the function') || message.includes('schema cache');
}

/**
 * The add door's refusals (0331, 0328): one errcode family with the reason in
 * the message, so the reason is what the card words. 42501 is "not your shop"
 * and stays its own sentence; a code the library does not hold and a product we
 * have withdrawn are two different sentences, because one is a stale screen and
 * the other is a product we took away.
 */
function addFailureFor(error: { code?: string; message?: string }): LibraryError {
  if (error.code === '42501') return new LibraryError('notAllowed');
  const message = error.message ?? '';
  if (message.includes('already_pending')) return new LibraryError('alreadyPending');
  if (message.includes('product_retired')) return new LibraryError('retired');
  if (message.includes('unknown_product')) return new LibraryError('unknown');
  if (message.includes('price_invalid') || message.includes('code_required')) {
    return new LibraryError('priceBad');
  }
  return new LibraryError('failed');
}

/**
 * Runs on the signed-in vendor's own session, so the library's own policy
 * answers (0325): a vendor reads, a customer does not. The search is the
 * database's fold, and the page limit is the database's clamp (0329), so this
 * side only says what was typed, which shelf, and where the last page ended.
 */
export function createSupabaseLibraryRepository(client: SupabaseClient): LibraryRepository {
  return {
    async probe() {
      // one row, the smallest page the function allows: the question is only
      // whether the door is there
      const { error } = await client.rpc('library_browse', { p_limit: 1 });
      if (!error) return true;
      return !missingFunction(error);
    },

    async sections() {
      const { data, error } = await client
        .from('library_sections')
        .select('id, name')
        .eq('is_active', true)
        .order('sort_order')
        .order('code');
      if (error) throw failureFor(error);
      return ((data ?? []) as LibrarySectionRow[]).map(parseSectionRow);
    },

    async page({ query, sectionId, cursor }) {
      const typed = query.trim();
      const { data, error } = await client.rpc('library_browse', {
        p_query: typed === '' ? null : typed,
        p_section: sectionId,
        p_after_key: cursor?.sortKey ?? null,
        p_after_code: cursor?.code ?? null,
        p_limit: LIBRARY_PAGE_SIZE,
      });
      if (error) throw failureFor(error);
      const products = ((data ?? []) as LibraryRow[]).map(parseLibraryRow);
      return { products, more: products.length === LIBRARY_PAGE_SIZE };
    },

    async add(vendorId, code, pricePiasters) {
      const { error } = await client.rpc('library_add_to_menu', {
        p_vendor_id: vendorId,
        p_code: code,
        p_price: pricePiasters,
      });
      if (error) throw addFailureFor(error);
    },
  };
}
