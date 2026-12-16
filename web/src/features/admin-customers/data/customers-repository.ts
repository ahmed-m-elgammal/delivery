import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parseCustomersPage,
  type AdminCustomer,
  type CustomersPage,
  type RawCustomersPage,
} from '../domain/customers.ts';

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

/** Demo build, no backend: a fixed page of customers, narrowed the same way the
 *  server narrows it, so the search box and the flagged chip do something. */
export const emptyCustomersRepository: CustomersRepository = {
  async list(query) {
    const search = query.search.trim().toLowerCase();
    const matched = demoRows().filter((row) => {
      if (query.flaggedOnly && !row.flagged) return false;
      if (search === '') return true;
      return [row.name, row.email, row.phone].some((field) => field.toLowerCase().includes(search));
    });
    const filtering = search !== '' || query.flaggedOnly;
    const rows = matched.slice(query.offset, query.offset + query.limit);
    return {
      flagAt: 2,
      windowDays: 90,
      total: filtering ? matched.length : DEMO_TOTAL,
      limit: query.limit,
      offset: query.offset,
      rows: filtering ? rows : demoRows(),
    };
  },
};

/** The demo build has no database: a page of customers, three of them flagged.
 *  Every row adds up (delivered + lost + open = orders) and refusals counts
 *  refused orders in the window (0092), so no row shows more refusals than
 *  orders it could have refused. */
const DEMO_TOTAL = 57;

/** A last order some days back, so the column shows a real day instead of a dash. */
const demoDaysAgo = (days: number): string => new Date(Date.now() - days * 86_400_000).toISOString();

/** Built on every read, so the days are counted from now and the server render
 *  and the browser agree. */
const demoRows = (): AdminCustomer[] => [
  { id: 'c1', name: 'هدى مصطفى', email: 'hoda@example.test', phone: '+201000000021', orders: 14, delivered: 11, lost: 2, open: 1, lastOrderAt: demoDaysAgo(1), refusals: 2, refusalsTotal: 2, lastRefusalAt: null, flagged: true, isBlocked: false },
  { id: 'c2', name: 'كريم فتحي', email: 'karim@example.test', phone: '+201000000022', orders: 9, delivered: 7, lost: 2, open: 0, lastOrderAt: demoDaysAgo(3), refusals: 2, refusalsTotal: 2, lastRefusalAt: null, flagged: true, isBlocked: false },
  { id: 'c3', name: 'سلمى عادل', email: 'salma@example.test', phone: '+201000000023', orders: 22, delivered: 19, lost: 2, open: 1, lastOrderAt: demoDaysAgo(6), refusals: 2, refusalsTotal: 2, lastRefusalAt: null, flagged: true, isBlocked: false },
  { id: 'c4', name: 'أحمد سمير', email: 'ahmed@example.test', phone: '+201000000024', orders: 6, delivered: 5, lost: 1, open: 0, lastOrderAt: demoDaysAgo(12), refusals: 1, refusalsTotal: 1, lastRefusalAt: null, flagged: false, isBlocked: true },
  { id: 'c5', name: 'نورهان حسن', email: 'nour@example.test', phone: '+201000000025', orders: 31, delivered: 28, lost: 1, open: 2, lastOrderAt: demoDaysAgo(2), refusals: 0, refusalsTotal: 1, lastRefusalAt: null, flagged: false, isBlocked: false },
  { id: 'c6', name: 'مصطفى رمضان', email: 'mostafa@example.test', phone: '+201000000026', orders: 18, delivered: 16, lost: 1, open: 1, lastOrderAt: demoDaysAgo(21), refusals: 1, refusalsTotal: 1, lastRefusalAt: null, flagged: false, isBlocked: false },
];
