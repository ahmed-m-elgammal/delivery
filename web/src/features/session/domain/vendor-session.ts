// The signed-in vendor identity and the two header switches. Fixture values
// now; the Supabase Auth session + vendors row later (tasks.md 4.1).
export interface VendorIdentity {
  id: string;
  branchId: string;
  nameAr: string;
  nameEn: string;
  branchAr: string;
  branchEn: string;
  initialAr: string;
  initialEn: string;
  isOpen: boolean;
}

export const demoVendor: VendorIdentity = {
  id: 'vendor-abu-tarek',
  branchId: 'branch-el-salam',
  nameAr: 'أبو طارق - السلام',
  nameEn: 'Abu Tarek - El Salam',
  branchAr: 'فرع السلام',
  branchEn: 'El Salam branch',
  initialAr: 'أ',
  initialEn: 'A',
  isOpen: true,
};
