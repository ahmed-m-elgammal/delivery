// The plain-language layer for the vendors list: one sentence for the whole
// list, one line under each vendor saying what its status means for a
// customer, and the busiest vendors as ranked bars. Pure functions, so the
// wording rules are tested without a browser.
import { formatPlural } from '../../../lib/format.ts';
import type { Locale } from '../../../i18n/locale-choice.ts';
import { countNoun } from '../../admin-ops/domain/counts-copy.ts';
import type { AdminVendor } from '../domain/vendors.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { count: (value: number) => string };

export type VendorCounts = { all: number; active: number; draft: number; suspended: number };

type T = (key: string, vars?: Record<string, string | number>) => string;

/** Each state names its own count, in the form the language wants for it. */
const CLAUSE = {
  active: {
    one: 'admin.plain.vendors.clause.active.one',
    two: 'admin.plain.vendors.clause.active.two',
    few: 'admin.plain.vendors.clause.active.few',
    many: 'admin.plain.vendors.clause.active.many',
  },
  draft: {
    one: 'admin.plain.vendors.clause.draft.one',
    two: 'admin.plain.vendors.clause.draft.two',
    few: 'admin.plain.vendors.clause.draft.few',
    many: 'admin.plain.vendors.clause.draft.many',
  },
  suspended: {
    one: 'admin.plain.vendors.clause.suspended.one',
    two: 'admin.plain.vendors.clause.suspended.two',
    few: 'admin.plain.vendors.clause.suspended.few',
    many: 'admin.plain.vendors.clause.suspended.many',
  },
} as const;

/**
 * How many vendors there are, and how many of them can take orders. Every count
 * goes through its own plural family: one template with four numbers dropped
 * into it cannot agree in Arabic at 1, 2, 3 and 11 at once.
 *
 * Both languages state the population in the multi-state sentence, for the same
 * reason: the total is what makes the clauses read as a split of it rather than
 * a list of unrelated figures. The English clause carries its own noun, so the
 * sentence repeats the word - "You have 12 vendors: 9 vendors taking orders, 2
 * vendors not live yet and 1 vendor suspended" - and that repetition is the
 * price of saying the population without a second family of noun-free clauses.
 * It was weighed, not missed: the noun in the clause is what fixed "1 not live
 * yet", which is ungrammatical, and dropping the total to hide the repeat would
 * have taken the population out of one language only.
 */
export function vendorsLead(counts: VendorCounts, t: T, locale: Locale): Plain {
  const total = countNoun(t, locale, counts.all, 'vendor');
  // a clause whose count is zero says nothing and costs the reader attention,
  // so the sentence only carries the states that are actually there
  const present = [
    { count: counts.active, keys: CLAUSE.active },
    { count: counts.draft, keys: CLAUSE.draft },
    { count: counts.suspended, keys: CLAUSE.suspended },
  ].filter((clause) => clause.count > 0);
  const clauses = present.map((clause) => formatPlural(clause.count, locale, t, clause.keys));
  if (clauses.length === 0) return { key: 'admin.plain.vendors.leadEmpty', vars: { total } };
  // One state means the total and the clause would say the same number twice:
  // «عندك محل واحد: محل واحد بيستقبل طلبات». The count is already in the clause,
  // so the sentence is the clause and no total in front of it.
  if (clauses.length === 1) {
    return {
      key: 'admin.plain.vendors.leadSolo',
      vars: { list: clauses[0] },
    };
  }
  // Two or more states: the total names the population, the clauses name the
  // split. The one-clause case returned above, so there is no single-clause
  // branch here to go stale.
  const list =
    locale === 'ar'
      ? clauses.join('، و')
      : `${clauses.slice(0, -1).join(', ')} and ${clauses[clauses.length - 1]}`;
  return { key: 'admin.plain.vendors.lead', vars: { total, list } };
}

/** One plain line under a vendor's name: what its status means for the customer. */
export function vendorStatusHint(vendor: Pick<AdminVendor, 'status' | 'isBusy'>): string {
  if (vendor.status === 'draft') return 'admin.plain.vendors.hint.draft';
  if (vendor.status === 'suspended') return 'admin.plain.vendors.hint.suspended';
  if (vendor.isBusy) return 'admin.plain.vendors.hint.busy';
  return 'admin.plain.vendors.hint.active';
}

/** The vendors that took orders today, busiest first. */
export function busiestVendors(
  vendors: AdminVendor[],
  nameOf: (vendor: AdminVendor) => string,
  limit = 6,
): { id: string; label: string; value: number }[] {
  return [...vendors]
    .filter((vendor) => vendor.ordersToday > 0)
    .sort((a, b) => b.ordersToday - a.ordersToday)
    .slice(0, limit)
    .map((vendor) => ({ id: vendor.id, label: nameOf(vendor), value: vendor.ordersToday }));
}
