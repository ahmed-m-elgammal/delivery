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

/**
 * loading: first read running. no-branch: signed in, but not linked to a vendor
 * branch. choosing: the login covers more than one store and none is chosen yet,
 * so the screen asks instead of acting for whichever was created first.
 */
export type VendorSessionStatus = 'loading' | 'ready' | 'no-branch' | 'choosing' | 'error';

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
  return buildStoreIdentity(
    { id: vendor.id, nameAr: str(vendor.name?.ar), nameEn: str(vendor.name?.en), branches: [branch] },
    branch,
  );
}

/** The same identity, from a store the session already resolved. */
export function buildStoreIdentity(store: VendorStore, branch: BranchRow): VendorIdentity {
  const nameAr = store.nameAr;
  const nameEn = store.nameEn;
  const branchName = str(branch.name);
  const ar = nameAr || nameEn;
  const en = nameEn || nameAr;
  return {
    id: store.id,
    branchId: branch.id,
    nameAr: ar,
    nameEn: en,
    branchAr: branchName,
    branchEn: branchName,
    initialAr: firstLetter(ar),
    initialEn: firstLetter(en).toUpperCase(),
  };
}

/**
 * One store the signed-in person is staff of, with the branches they can see.
 *
 * A login can cover more than one store (a chain, or someone who runs two
 * places). The dashboard acts for one at a time, and that one is chosen, never
 * inferred: see actingStore below.
 */
export interface VendorStore {
  id: string;
  nameAr: string;
  nameEn: string;
  /** Active branches, oldest first. Empty when the store has no open branch. */
  branches: BranchRow[];
}

export interface StoreRow {
  id: string;
  name: { ar?: unknown; en?: unknown } | null;
}

export interface BranchStoreRow {
  id: string;
  vendor_id: string;
  name: string | null;
}

/** The stores a login may act for, oldest membership first, each with its active branches. */
export function buildVendorStores(stores: StoreRow[], branches: BranchStoreRow[]): VendorStore[] {
  return stores.map((store) => {
    const nameAr = str(store.name?.ar);
    const nameEn = str(store.name?.en);
    return {
      id: store.id,
      nameAr: nameAr || nameEn,
      nameEn: nameEn || nameAr,
      branches: branches
        .filter((branch) => branch.vendor_id === store.id)
        .map((branch) => ({ id: branch.id, name: branch.name })),
    };
  });
}

/**
 * Which store the dashboard acts for: the stored choice when it is still one of
 * theirs, the only store when the login covers one, and null when the login
 * covers more than one and nothing valid is stored, which is the screen's cue to
 * ask. A store the person has since lost is not acted for, so a stale choice
 * cannot point the dashboard at a store they no longer work at.
 */
export function actingStore(stores: VendorStore[], stored: string | null): string | null {
  if (stores.length === 0) return null;
  const known = (id: string | null): id is string => id !== null && stores.some((store) => store.id === id);
  if (known(stored)) return stored;
  return stores.length === 1 ? stores[0].id : null;
}

/** The branch a store's screens read: its oldest active one. */
export function firstBranch(store: VendorStore): BranchRow | null {
  return store.branches[0] ?? null;
}
