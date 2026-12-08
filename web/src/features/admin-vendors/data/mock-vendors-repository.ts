import type { AdminVendor } from '../domain/vendors';
import type { AdminVendorsRepository } from '../domain/vendors-repository';

const VENDORS: AdminVendor[] = [
  { id: 'v1', slug: 'v1', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', typeCode: 'restaurant', status: 'active', deliveryMode: 'platform_riders', isBusy: false, staffCount: 1, branchCount: 2, ordersToday: 4, ordersTodayCancelled: 1 },
  { id: 'v2', slug: 'v2', nameAr: 'بيتزا كورنر', nameEn: 'Pizza Corner', typeCode: 'restaurant', status: 'active', deliveryMode: 'own_riders', isBusy: true, staffCount: 1, branchCount: 1, ordersToday: 2, ordersTodayCancelled: 0 },
  { id: 'v3', slug: 'v3', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', typeCode: 'market', status: 'active', deliveryMode: 'platform_riders', isBusy: false, staffCount: 1, branchCount: 1, ordersToday: 0, ordersTodayCancelled: 0 },
  { id: 'v4', slug: 'v4', nameAr: 'سوبر ماركت النور', nameEn: 'El Nour Supermarket', typeCode: 'supermarket', status: 'draft', deliveryMode: 'platform_riders', isBusy: false, staffCount: 1, branchCount: 1, ordersToday: 0, ordersTodayCancelled: 0 },
  { id: 'v5', slug: 'v5', nameAr: 'محل الأمل للهدايا', nameEn: 'El Amal Gifts', typeCode: 'store', status: 'suspended', deliveryMode: 'platform_riders', isBusy: false, staffCount: 1, branchCount: 1, ordersToday: 0, ordersTodayCancelled: 0 },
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

export const adminVendorsRepository: AdminVendorsRepository = {
  list: () => Promise.resolve(demoState(VENDORS)),
  create: () => Promise.resolve('demo'),
  setStatus: () => Promise.resolve(),
  assignOwner: () => Promise.resolve(),
};
