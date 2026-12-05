// The plain-language layer for the customers list: one sentence for the page,
// a plain line under each customer, and the customers who refused the most as
// ranked bars. Pure functions, so the wording rules are tested without a
// browser.
import type { AdminCustomer, CustomersPage } from '../domain/customers.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

/** The nouns the page sentence counts, each with four agreeing forms. */
export type CustomerNoun = 'customer' | 'order' | 'day' | 'lastDays' | 'flaggedGroup' | 'refusedOrder';

export type PlainFormat = {
  count: (value: number) => string;
  /** A count with its noun, agreeing at every plural branch. Required: a bare
   *  count in front of a noun is the bug this formatter exists to prevent. */
  countNoun: (value: number, noun: CustomerNoun) => string;
};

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
      vars: { shown: f.count(shown), totalCustomers: f.countNoun(page.total, 'customer') },
    };
  }
  return {
    key: 'admin.plain.customers.lead',
    vars: {
      shown: f.count(shown),
      totalCustomers: f.countNoun(page.total, 'customer'),
      flagged: f.countNoun(flagged, 'flaggedGroup'),
      countOrders: f.countNoun(page.flagAt, 'order'),
      days: f.countNoun(page.windowDays, 'lastDays'),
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
