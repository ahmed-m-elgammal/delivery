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

const MINUTE = 60_000;
const ago = (minutes: number) => new Date(Date.now() - minutes * MINUTE).toISOString();

/**
 * Demo build, no backend. A handful of customers, so the page's sentence, its
 * "refused N orders or more" clause and the flag itself can be read and driven
 * instead of only the empty variant. Refusal counts sit on both sides of the
 * boundary the sentence names (flagAt 2): 3 and 2 are flagged, 1 and 0 are not,
 * and one of them is blocked as well as flagged.
 */
const DEMO_CUSTOMERS: AdminCustomer[] = [
  {
    id: 'c1', name: 'سارة محمد', email: 'sara@example.com', phone: '01000000021',
    orders: 9, delivered: 6, lost: 3, open: 0,
    lastOrderAt: ago(18), refusals: 3, refusalsTotal: 4, lastRefusalAt: ago(40),
    flagged: true, isBlocked: false,
  },
  {
    id: 'c2', name: 'يوسف إبراهيم', email: 'youssef@example.com', phone: '01000000022',
    orders: 5, delivered: 3, lost: 2, open: 0,
    lastOrderAt: ago(95), refusals: 2, refusalsTotal: 2, lastRefusalAt: ago(120),
    flagged: true, isBlocked: false,
  },
  {
    id: 'c3', name: 'منى خالد', email: 'mona@example.com', phone: '01000000023',
    orders: 12, delivered: 11, lost: 1, open: 0,
    lastOrderAt: ago(35), refusals: 1, refusalsTotal: 3, lastRefusalAt: ago(300),
    flagged: false, isBlocked: false,
  },
  {
    id: 'c4', name: 'عمر حسن', email: 'omar@example.com', phone: '01000000024',
    orders: 4, delivered: 4, lost: 0, open: 0,
    lastOrderAt: ago(200), refusals: 0, refusalsTotal: 0, lastRefusalAt: null,
    flagged: false, isBlocked: false,
  },
  {
    id: 'c5', name: 'كريم أحمد', email: 'karim@example.com', phone: '01000000025',
    orders: 7, delivered: 2, lost: 4, open: 1,
    lastOrderAt: ago(12), refusals: 4, refusalsTotal: 6, lastRefusalAt: ago(15),
    flagged: true, isBlocked: true,
  },
];

export const demoCustomersRepository: CustomersRepository = {
  async list(query) {
    const needle = query.search.trim().toLowerCase();
    const matching = DEMO_CUSTOMERS.filter((row) => !query.flaggedOnly || row.flagged).filter(
      (row) =>
        !needle ||
        [row.name, row.email, row.phone].some((value) => value.toLowerCase().includes(needle)),
    );
    return {
      flagAt: 2,
      windowDays: 90,
      total: matching.length,
      limit: query.limit,
      offset: query.offset,
      rows: matching.slice(query.offset, query.offset + query.limit),
    };
  },
};
