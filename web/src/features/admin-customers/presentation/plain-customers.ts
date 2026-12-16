// The plain-language layer for the customers list: a plain line under each
// customer and the customers who refused the most as ranked bars. Pure
// functions, so the wording rules are tested without a browser.
import type { AdminCustomer } from '../domain/customers.ts';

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
