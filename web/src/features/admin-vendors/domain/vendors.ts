// Admin vendors list. Read-only: create and edit come with tasks.md 3.3.
// Statuses and delivery modes are the column values of the vendors table
// (schema-v1 section 3); the type is the vendor_types code.

export type VendorStatus = 'draft' | 'active' | 'suspended';
export type VendorDeliveryMode = 'platform_riders' | 'own_riders';

export interface AdminVendor {
  id: string;
  nameAr: string;
  nameEn: string;
  typeCode: 'restaurant' | 'market' | 'supermarket' | 'store';
  status: VendorStatus;
  deliveryMode: VendorDeliveryMode;
  isBusy: boolean;
  branchCount: number;
  ordersToday: number;
}

export type StatusFilter = VendorStatus | 'all';

export interface VendorFilter {
  status: StatusFilter;
  query: string;
}

export const STATUS_FILTERS: StatusFilter[] = ['all', 'active', 'draft', 'suspended'];

/** Lowercase, collapse spaces, and fold the Arabic letter variants people mix. */
export function normalizeSearch(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/\s+/g, ' ');
}

const STATUS_RANK: Record<VendorStatus, number> = { active: 0, draft: 1, suspended: 2 };

export function filterVendors(vendors: AdminVendor[], filter: VendorFilter): AdminVendor[] {
  const query = normalizeSearch(filter.query);
  return vendors
    .filter((vendor) => filter.status === 'all' || vendor.status === filter.status)
    .filter(
      (vendor) =>
        query === '' ||
        normalizeSearch(vendor.nameAr).includes(query) ||
        normalizeSearch(vendor.nameEn).includes(query),
    )
    .sort(
      (a, b) =>
        STATUS_RANK[a.status] - STATUS_RANK[b.status] || a.nameEn.localeCompare(b.nameEn, 'en'),
    );
}

export function countByStatus(vendors: AdminVendor[]): Record<StatusFilter, number> {
  const counts: Record<StatusFilter, number> = { all: vendors.length, active: 0, draft: 0, suspended: 0 };
  for (const vendor of vendors) counts[vendor.status] += 1;
  return counts;
}
