import type { SupabaseClient } from '@supabase/supabase-js';
import { parseCustomersPage, type CustomersPage, type RawCustomersPage } from '../domain/customers.ts';

export interface CustomersQuery {
  search: string;
  flaggedOnly: boolean;
  limit: number;
  offset: number;
}

export interface CustomersRepository {
  list(query: CustomersQuery): Promise<CustomersPage>;
}

/** One rpc per page, run as the signed-in admin; the server refuses anyone else. */
export function createSupabaseCustomersRepository(client: SupabaseClient): CustomersRepository {
  return {
    async list(query) {
      const { data, error } = await client.rpc('admin_customers', {
        p_search: query.search.trim() || null,
        p_flagged_only: query.flaggedOnly,
        p_limit: query.limit,
        p_offset: query.offset,
      });
      if (error) throw new Error(error.message);
      return parseCustomersPage(data as RawCustomersPage);
    },
  };
}

/** Demo build, no backend: nobody to list. */
export const emptyCustomersRepository: CustomersRepository = {
  async list(query) {
    return { flagAt: 2, windowDays: 90, total: 0, limit: query.limit, offset: 0, rows: [] };
  },
};
