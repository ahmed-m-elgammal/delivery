// The plain-language layer for the customers list: one sentence for the page,
// a plain line under each customer, and the customers who refused the most as
// ranked bars. Pure functions, so the wording rules are tested without a
// browser.
import type { AdminCustomer, CustomersPage } from '../domain/customers.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { count: (value: number) => string };

/** How many customers this page shows, and how many of them are flagged. */
export function customersLead(page: CustomersPage, f: PlainFormat): Plain {
  const shown = page.rows.length;
  const flagged = page.rows.filter((row) => row.flagged).length;
  // An empty page has nothing to count, and "0 of 0" reads as a broken
  // counter rather than as a quiet page, so it states no counts at all.
  if (shown === 0) return { key: 'admin.plain.customers.leadEmpty', vars: {} };
  if (flagged === 0) {
    return {
      key: 'admin.plain.customers.leadNone',
      vars: { shown: f.count(shown), total: f.count(page.total) },
    };
  }
  return {
    key: 'admin.plain.customers.lead',
    vars: {
      shown: f.count(shown),
      total: f.count(page.total),
      flagged: f.count(flagged),
      count: f.count(page.flagAt),
      days: f.count(page.windowDays),
    },
  };
}

/** One plain line under a customer's name. */
export function customerHintKey(customer: Pick<AdminCustomer, 'flagged' | 'isBlocked'>): string {
  if (customer.isBlocked) return 'admin.plain.customers.hint.blocked';
  if (customer.flagged) return 'admin.plain.customers.hint.flagged';
  return 'admin.plain.customers.hint.ok';
}

/** The customers on this page who refused the most, worst first. */
export function topRefusers(
  rows: AdminCustomer[],
  nameOf: (customer: AdminCustomer) => string,
  limit = 6,
): { id: string; label: string; value: number }[] {
  return [...rows]
    .filter((row) => row.refusals > 0)
    .sort((a, b) => b.refusals - a.refusals)
    .slice(0, limit)
    .map((row) => ({ id: row.id, label: nameOf(row), value: row.refusals }));
}
