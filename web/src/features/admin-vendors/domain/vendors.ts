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
  /** A vendor_types code. Read as a string, not a union: the table is the list
   *  (0003), and a type added there later has to be able to reach a screen. */
  typeCode: string;
  status: VendorStatus;
  deliveryMode: VendorDeliveryMode;
  isBusy: boolean;
  /**
   * The numbers the shop can be called on, one per branch that has one, in the
   * order the branches were made (vendor_branches.phones, 0003/0051). Null when
   * the branch read failed: that is not the same as a shop with no number, and
   * the screen says so instead of telling the operator there is none.
   */
  phones: VendorPhone[] | null;
  /** When true, this shop's orders confirm themselves and are ready at once
   *  (0315), so a rider is sent without the shop touching the dashboard. */
  autoConfirm: boolean;
  branchCount: number;
  staffCount: number;
  ordersToday: number;
  /** Orders placed today that were cancelled, shown on their own line (0151). */
  ordersTodayCancelled: number;
}

/** One number a shop answers on, and the branch it belongs to. */
export interface VendorPhone {
  /** The branch's name, or '' when it has none: a shop may keep one unnamed. */
  branch: string;
  number: string;
}

/** The number the list shows: one is enough to make the call. */
export function firstPhone(vendor: AdminVendor): VendorPhone | null {
  return vendor.phones && vendor.phones.length > 0 ? vendor.phones[0] : null;
}

/** A tel: link target: digits and a leading plus only, the way a phone dials. */
export function telHref(phone: string): string {
  return `tel:${phone.replace(/[^\d+]/g, '')}`;
}

export type VendorType = AdminVendor['typeCode'];
/**
 * The fallback list for a demo build or a type read that failed, used only when
 * the live `vendor_types` read comes back empty (VendorCreateForm). It carries
 * every kind the table seeds - `pharmacy` (0341) and `home_kitchen` (0342)
 * included - so a degraded console still offers one; the names are the codes,
 * because a fallback has no row to read them from.
 */
export const VENDOR_TYPES: VendorType[] = [
  'restaurant',
  'market',
  'pharmacy',
  'supermarket',
  'store',
  'home_kitchen',
];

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

/** One type the picker offers, as vendor_types holds it (0003). */
export interface VendorTypeOption {
  code: string;
  nameAr: string;
  nameEn: string;
}

/**
 * What the edit screen changes: the two names, the type and the delivery mode.
 * The slug is not here on purpose: it is the address the shop is known by, and
 * an edit must not move it. The type is a code, not a union: the list comes from
 * vendor_types at run time, so a type added there is offered and accepted with no
 * code change here, and the database is the one that says what exists.
 */
export interface VendorEdit {
  nameAr: string;
  nameEn: string;
  typeCode: string;
  deliveryMode: VendorDeliveryMode;
  /** On: the order confirms itself and is ready the moment it lands, so a rider
   *  can be assigned and go (0315). Off: the shop moves its own orders. */
  autoConfirm: boolean;
}

/** The edit screen's own check, before the database is asked. */
export function validateVendorEdit(edit: VendorEdit): VendorFailure | null {
  if (edit.nameAr.trim() === '' || edit.nameEn.trim() === '') return 'invalid';
  if (edit.typeCode.trim() === '') return 'invalid';
  if (edit.deliveryMode !== 'platform_riders' && edit.deliveryMode !== 'own_riders') {
    return 'invalid';
  }
  return null;
}

/** The type's name in the console's language, or its code when the table has no
 *  name for it: a type retired since the shop was created still has to read. */
export function typeLabel(types: VendorTypeOption[], code: string, locale: string): string {
  const found = types.find((type) => type.code === code);
  if (!found) return code;
  return locale === 'ar'
    ? found.nameAr || found.nameEn || code
    : found.nameEn || found.nameAr || code;
}

/** The edit the form starts from, so a save with nothing touched is not a change. */
export function editOf(vendor: AdminVendor): VendorEdit {
  return {
    nameAr: vendor.nameAr,
    nameEn: vendor.nameEn,
    typeCode: vendor.typeCode,
    deliveryMode: vendor.deliveryMode,
    autoConfirm: vendor.autoConfirm,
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
  if (
    /vendor:(bad_slug|name_needs_ar_and_en|bad_status|bad_commission|bad_type|bad_delivery_mode)/.test(
      message,
    )
  ) {
    return 'invalid';
  }
  return 'failed';
}

/** The sentence the edit sheet shows for a refusal: one key per failure. */
export function editFailureKey(failure: VendorFailure): string {
  return `admin.vendors.failure.${failure}`;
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
