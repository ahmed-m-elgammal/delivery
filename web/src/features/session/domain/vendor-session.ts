// The signed-in vendor identity. Read from vendor_staff -> vendors ->
// vendor_branches on the person's own session (RLS decides what they see).
export interface VendorIdentity {
  id: string;
  branchId: string;
  nameAr: string;
  nameEn: string;
  branchAr: string;
  branchEn: string;
  initialAr: string;
  initialEn: string;
}

/** loading: first read running. no-branch: signed in, but not linked to a vendor branch. */
export type VendorSessionStatus = 'loading' | 'ready' | 'no-branch' | 'error';

/** Used only by a build with no Supabase config (the demo seam). */
export const demoVendor: VendorIdentity = {
  id: 'vendor-abu-tarek',
  branchId: 'branch-el-salam',
  nameAr: 'أبو طارق - السلام',
  nameEn: 'Abu Tarek - El Salam',
  branchAr: 'فرع السلام',
  branchEn: 'El Salam branch',
  initialAr: 'أ',
  initialEn: 'A',
};

export interface VendorRow {
  id: string;
  name: { ar?: unknown; en?: unknown } | null;
}

export interface BranchRow {
  id: string;
  name: string | null;
}

const str = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');
const firstLetter = (text: string): string => Array.from(text)[0] ?? '';

/** Builds the identity from the two rows, falling back to the other language when one is empty. */
export function buildVendorIdentity(vendor: VendorRow, branch: BranchRow): VendorIdentity {
  const nameAr = str(vendor.name?.ar);
  const nameEn = str(vendor.name?.en);
  const branchName = str(branch.name);
  const ar = nameAr || nameEn;
  const en = nameEn || nameAr;
  return {
    id: vendor.id,
    branchId: branch.id,
    nameAr: ar,
    nameEn: en,
    branchAr: branchName,
    branchEn: branchName,
    initialAr: firstLetter(ar),
    initialEn: firstLetter(en).toUpperCase(),
  };
}
