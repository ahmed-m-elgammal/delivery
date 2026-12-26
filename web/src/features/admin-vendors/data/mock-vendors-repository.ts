import { INTERNAL_DOMAIN, loginAddress } from '../domain/vendor-login.ts';
import type { AdminVendor, NewVendor } from '../domain/vendors';
import type { AdminBranch } from '../domain/branch-location';
import type { AdminVendorsRepository } from '../domain/vendors-repository';

// Demo numbers, in the shape the branches hold them (0003): one shop with two
// branches and two numbers, one with a single number, and one with none at all,
// so the three states of the row can be read on a build with no backend.
const VENDORS: AdminVendor[] = [
{ id: 'v1', slug: 'v1', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', typeCode: 'restaurant', status: 'active', deliveryMode: 'platform_riders', autoConfirm: true, isBusy: false, staffCount: 1, branchCount: 2, ordersToday: 4, ordersTodayCancelled: 1, phones: [{ branch: 'Arish', number: '+20643720001' }, { branch: 'El Rawda', number: '+201000000001' }] },
  { id: 'v2', slug: 'v2', nameAr: 'بيتزا كورنر', nameEn: 'Pizza Corner', typeCode: 'restaurant', status: 'active', deliveryMode: 'own_riders', autoConfirm: false, isBusy: true, staffCount: 1, branchCount: 1, ordersToday: 2, ordersTodayCancelled: 0, phones: [{ branch: 'Arish', number: '+201234567890' }] },
  { id: 'v3', slug: 'v3', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', typeCode: 'market', status: 'active', deliveryMode: 'platform_riders', autoConfirm: false, isBusy: false, staffCount: 1, branchCount: 1, ordersToday: 0, ordersTodayCancelled: 0, phones: [{ branch: 'main', number: '+201001234567' }] },
  { id: 'v4', slug: 'v4', nameAr: 'سوبر ماركت النور', nameEn: 'El Nour Supermarket', typeCode: 'supermarket', status: 'draft', deliveryMode: 'platform_riders', autoConfirm: false, isBusy: false, staffCount: 1, branchCount: 1, ordersToday: 0, ordersTodayCancelled: 0, phones: [] },
  { id: 'v5', slug: 'v5', nameAr: 'محل الأمل للهدايا', nameEn: 'El Amal Gifts', typeCode: 'store', status: 'suspended', deliveryMode: 'platform_riders', autoConfirm: false, isBusy: false, staffCount: 1, branchCount: 1, ordersToday: 0, ordersTodayCancelled: 0, phones: [{ branch: 'main', number: '+201112223334' }] },
];

// `?demoVendorState=active|draft|suspended` puts every demo vendor in that one
// state, so the one-state lead - the sentence the vendors screen shows whenever
// the list is all in one state - can be read on a real screen instead of only in
// a test. Demo only, the same shape as `?demoFail` and `?demoRows`: it exists in
// a build with no backend, and every other build reads the rows whole.
function demoState(rows: AdminVendor[]): AdminVendor[] {
  if (typeof window === 'undefined') return rows;
  const asked = new URLSearchParams(window.location.search).get('demoVendorState');
  if (asked !== 'active' && asked !== 'draft' && asked !== 'suspended') return rows;
  return rows.map((row) => ({ ...row, status: asked }));
}

// Demo branches, kept for the session so a point saved on a build with no
// backend stays where it was put. One branch starts with a point and one
// without, so both states of the panel can be read without a database.
const BRANCHES: Record<string, AdminBranch[]> = {};

function seedBranches(vendorId: string): AdminBranch[] {
  return [
    {
      id: `${vendorId}-b1`,
      name: 'Arish',
      address: 'El Arish, North Sinai',
      point: { lat: 31.1316, lon: 33.7984 },
      isActive: true,
    },
    {
      id: `${vendorId}-b2`,
      name: 'El Rawda',
      address: 'El Rawda, El Arish',
      point: null,
      isActive: true,
    },
  ];
}

function demoBranches(vendorId: string): AdminBranch[] {
  BRANCHES[vendorId] ??= seedBranches(vendorId);
  return BRANCHES[vendorId];
}

// What a demo build remembers about the shops added in it, so the login it
// reports is built the way the function builds one: from the shop's English
// name. Without this the demo shows an address no shop has.
const CREATED: Record<string, NewVendor> = {};

export const adminVendorsRepository: AdminVendorsRepository = {
  list: () => Promise.resolve(demoState(VENDORS)),
  create: (vendor) => {
    const id = `demo-${Object.keys(CREATED).length + 1}`;
    CREATED[id] = vendor;
    return Promise.resolve(id);
  },
  setStatus: () => Promise.resolve(),
  // A demo build keeps the change in its own list, so the row the admin edited
  // is the row he reads back.
  edit: (vendorId, edit) => {
    const row = VENDORS.find((vendor) => vendor.id === vendorId);
    if (row) {
      row.nameAr = edit.nameAr.trim();
      row.nameEn = edit.nameEn.trim();
      row.typeCode = edit.typeCode;
      row.deliveryMode = edit.deliveryMode;
      row.autoConfirm = edit.autoConfirm;
    }
    return Promise.resolve();
  },
  // The types a real build reads from vendor_types, with the names that table
  // holds (0003, and 0341 for the pharmacy). A demo build is where a change is
  // looked at before the database has it, so a kind missing here is a kind
  // nobody can try.
  types: () =>
    Promise.resolve([
      { code: 'restaurant', nameAr: 'مطعم', nameEn: 'Restaurant' },
      { code: 'market', nameAr: 'ماركت', nameEn: 'Market' },
      { code: 'pharmacy', nameAr: 'صيدلية', nameEn: 'Pharmacy' },
      { code: 'supermarket', nameAr: 'سوبر ماركت', nameEn: 'Supermarket' },
      { code: 'store', nameAr: 'محل', nameEn: 'Store' },
    ]),
  assignOwner: () => Promise.resolve(),
  // A demo build has no function to call: the login it reports is the address
  // the form showed, so the panel after the action can still be read.
  createOwnerLogin: (vendorId, login) => {
    const existing = (login.existingEmail ?? '').trim();
    if (existing !== '') return Promise.resolve({ email: existing, created: false });
    const vendor = CREATED[vendorId];
    return Promise.resolve({
      email: vendor ? loginAddress(vendor.nameEn, vendor.slug) : `demo_shop@${INTERNAL_DOMAIN}`,
      created: true,
    });
  },
  // A demo build has no function to call, and nothing to change: the answer is
  // the address the shop's own login was made with, so the panel after the
  // action can still be read on a screen with no backend.
  resetOwnerPassword: (vendorId) => {
    const made = CREATED[vendorId];
    if (made) {
      return Promise.resolve({ status: 'reset' as const, email: loginAddress(made.nameEn, made.slug) });
    }
    const vendor = VENDORS.find((row) => row.id === vendorId);
    return Promise.resolve({
      status: 'reset' as const,
      email: vendor ? loginAddress(vendor.nameEn, vendor.slug) : `demo_shop@${INTERNAL_DOMAIN}`,
    });
  },
  ownerLogin: (vendorId) => {
    const made = CREATED[vendorId];
    if (made) {
      return Promise.resolve({ status: 'owner' as const, email: loginAddress(made.nameEn, made.slug) });
    }
    const vendor = VENDORS.find((row) => row.id === vendorId);
    return Promise.resolve({
      status: 'owner' as const,
      email: vendor ? loginAddress(vendor.nameEn, vendor.slug) : `demo_shop@${INTERNAL_DOMAIN}`,
    });
  },
  branches: (vendorId) => Promise.resolve(demoBranches(vendorId)),
  setBranchLocation: (branchId, point) => {
    for (const rows of Object.values(BRANCHES)) {
      const branch = rows.find((row) => row.id === branchId);
      if (branch) branch.point = point;
    }
    return Promise.resolve();
  },
};
