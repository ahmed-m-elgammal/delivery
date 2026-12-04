// The plain-language layer for the vendors list: one sentence for the whole
// list, one line under each vendor saying what its status means for a
// customer, and the busiest vendors as ranked bars. Pure functions, so the
// wording rules are tested without a browser.
import type { AdminVendor } from '../domain/vendors.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { count: (value: number) => string };

export type VendorCounts = { all: number; active: number; draft: number; suspended: number };

/** How many vendors there are, and how many of them can take orders. */
export function vendorsLead(counts: VendorCounts, f: PlainFormat): Plain {
  return {
    key: 'admin.plain.vendors.lead',
    vars: {
      total: f.count(counts.all),
      active: f.count(counts.active),
      draft: f.count(counts.draft),
      suspended: f.count(counts.suspended),
    },
  };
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
