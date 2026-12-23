// Admin vendors: list, add (as a draft), assign the owner login, activate or suspend.
// Statuses and delivery modes are the column values of the vendors table
// (schema-v1 section 3); the type is the vendor_types code.

export type VendorStatus = 'draft' | 'active' | 'suspended';
export type VendorDeliveryMode = 'platform_riders' | 'own_riders';

export interface AdminVendor {
  id: string;
  slug: string;
  nameAr: string;
  nameEn: string;
  typeCode: 'restaurant' | 'market' | 'supermarket' | 'store';
  status: VendorStatus;
  deliveryMode: VendorDeliveryMode;
  isBusy: boolean;
  branchCount: number;
  staffCount: number;
  ordersToday: number;
  /** Orders placed today that were cancelled, shown on their own line (0151). */
  ordersTodayCancelled: number;
}

export type VendorType = AdminVendor['typeCode'];
export const VENDOR_TYPES: VendorType[] = ['restaurant', 'market', 'supermarket', 'store'];

/** What the admin types to add a vendor. It starts as a draft. */
export interface NewVendor {
  typeCode: VendorType;
  slug: string;
  nameAr: string;
  nameEn: string;
  deliveryMode: VendorDeliveryMode;
}

export type VendorFailure =
  | 'notAllowed'
  | 'slugTaken'
  | 'invalid'
  | 'needsStaff'
  | 'noUser'
  | 'notFound'
  | 'hasOrders'
  | 'hasPromos'
  | 'hasRiders'
  | 'failed';

export class VendorsError extends Error {
  readonly code: VendorFailure;
  constructor(code: VendorFailure) {
    super(`vendors:${code}`);
    this.code = code;
  }
}

/** The slug rule the database enforces, checked first so the form can say so. */
export const SLUG_PATTERN = /^[a-z0-9][a-z0-9-]{1,62}$/;

/** The fields a draft is missing, in the order the form shows them. */
export type VendorField = 'nameAr' | 'nameEn' | 'slug';

export function missingVendorFields(vendor: NewVendor): VendorField[] {
  const missing: VendorField[] = [];
  if (vendor.nameAr.trim() === '') missing.push('nameAr');
  if (vendor.nameEn.trim() === '') missing.push('nameEn');
  if (!SLUG_PATTERN.test(vendor.slug)) missing.push('slug');
  return missing;
}

export function validateNewVendor(vendor: NewVendor): VendorFailure | null {
  if (!SLUG_PATTERN.test(vendor.slug)) return 'invalid';
  if (vendor.nameAr.trim() === '' || vendor.nameEn.trim() === '') return 'invalid';
  return null;
}

/** What the edit screen changes: the two names, the type and the delivery mode.
 *  The slug is not here on purpose: it is the address the shop is known by, and
 *  an edit must not move it. */
export interface VendorEdit {
  nameAr: string;
  nameEn: string;
  typeCode: VendorType;
  deliveryMode: VendorDeliveryMode;
}

/** The edit screen's own check, before the database is asked. */
export function validateVendorEdit(edit: VendorEdit): VendorFailure | null {
  if (edit.nameAr.trim() === '' || edit.nameEn.trim() === '') return 'invalid';
  if (!VENDOR_TYPES.includes(edit.typeCode)) return 'invalid';
  if (edit.deliveryMode !== 'platform_riders' && edit.deliveryMode !== 'own_riders') {
    return 'invalid';
  }
  return null;
}

/** The edit the form starts from, so a save with nothing touched is not a change. */
export function editOf(vendor: AdminVendor): VendorEdit {
  return {
    nameAr: vendor.nameAr,
    nameEn: vendor.nameEn,
    typeCode: vendor.typeCode,
    deliveryMode: vendor.deliveryMode,
  };
}

/** Map a database error to the failure the screen words. */
export function vendorFailureFor(error: { code?: string; message?: string }): VendorFailure {
  if (error.code === '42501') return 'notAllowed';
  const message = error.message ?? '';
  if (message.includes('vendor:slug_taken')) return 'slugTaken';
  if (message.includes('vendor:needs_staff_and_branch')) return 'needsStaff';
  if (message.includes('vendor:user_not_found')) return 'noUser';
  if (message.includes('vendor:not_found')) return 'notFound';
  if (message.includes('vendor:has_orders')) return 'hasOrders';
  if (message.includes('vendor:has_promos')) return 'hasPromos';
  if (message.includes('vendor:has_riders')) return 'hasRiders';
  if (
    /vendor:(bad_slug|name_needs_ar_and_en|bad_status|bad_commission|bad_type|bad_delivery_mode)/.test(
      message,
    )
  ) {
    return 'invalid';
  }
  return 'failed';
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
