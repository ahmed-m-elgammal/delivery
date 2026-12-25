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

export type LibraryFailure = 'notAllowed' | 'failed';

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
  /** The shelves, in the order the import put them in. */
  sections(): Promise<LibrarySection[]>;
  page(query: LibraryQuery): Promise<LibraryPage>;
}

/** 42501 is the refusal the library functions raise for a caller who is not a vendor or an admin. */
function failureFor(error: { code?: string }): LibraryError {
  return new LibraryError(error.code === '42501' ? 'notAllowed' : 'failed');
}

/**
 * Runs on the signed-in vendor's own session, so the library's own policy
 * answers (0325): a vendor reads, a customer does not. The search is the
 * database's fold, and the page limit is the database's clamp (0329), so this
 * side only says what was typed, which shelf, and where the last page ended.
 */
export function createSupabaseLibraryRepository(client: SupabaseClient): LibraryRepository {
  return {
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
  };
}
