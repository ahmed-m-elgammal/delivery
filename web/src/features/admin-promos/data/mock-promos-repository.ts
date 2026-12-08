// The demo build's admin promos. The queue is the half of this feature anyone
// would show someone, and it cannot be shown at all against an empty list, so
// the demo carries two platform codes and three vendor submissions: one
// waiting, one already live and one refused. The rules match the server's -
// only a waiting row can be decided, approving records who approved it, a
// rejection names nobody - so the screen moves the way it will move live.
import type { Promo, PromoDraft, VendorPromo } from '../domain/promos.ts';
import type { PromosRepository } from './promos-repository.ts';

/** Pounds in the form, piasters in the row (the repo money rule). */
const piasters = (pounds: string): number | null => {
  const value = Number(pounds.trim());
  return Number.isFinite(value) && value > 0 ? Math.round(value * 100) : null;
};

const platform: Promo[] = [
  {
    id: 'demo-platform-1',
    code: 'WELCOME10',
    appliesTo: 'products',
    discountType: 'percent',
    value: 10,
    maxDiscount: 5000,
    totalLimit: 200,
    startsAt: '2026-12-01',
    expiresAt: '2026-12-31',
    reuseMode: 'single_use',
    state: 'live',
    uses: 12,
    discountGiven: 18400,
  },
  {
    id: 'demo-platform-2',
    code: 'FREEDEL',
    appliesTo: 'delivery_fee',
    discountType: 'free_delivery',
    value: null,
    maxDiscount: null,
    totalLimit: null,
    startsAt: '2026-12-01',
    expiresAt: '2027-01-31',
    reuseMode: 'reusable_until_expiry',
    state: 'off',
    uses: 0,
    discountGiven: 0,
  },
];

const vendor: VendorPromo[] = [
  {
    id: 'demo-vendor-1',
    code: 'GRILL15',
    vendorName: { ar: 'مشويات البحر', en: 'Sea Grill' },
    appliesTo: 'products',
    discountType: 'percent',
    value: 15,
    maxDiscount: null,
    totalLimit: null,
    startsAt: '2026-12-08',
    expiresAt: '2026-12-22',
    status: 'pending',
    approvedByName: null,
    uses: 0,
    discountGiven: 0,
  },
  {
    id: 'demo-vendor-2',
    code: 'MARKET5',
    vendorName: { ar: 'سوق الخير', en: 'Al Khair Market' },
    appliesTo: 'products',
    discountType: 'fixed',
    value: 500,
    maxDiscount: null,
    totalLimit: 100,
    startsAt: '2026-12-02',
    expiresAt: '2026-12-20',
    status: 'active',
    approvedByName: 'Marketak',
    uses: 3,
    discountGiven: 1500,
  },
  {
    id: 'demo-vendor-3',
    code: 'TOOBIG',
    vendorName: { ar: 'مطعم النخيل', en: 'Palm Kitchen' },
    appliesTo: 'products',
    discountType: 'percent',
    value: 90,
    maxDiscount: null,
    totalLimit: null,
    startsAt: '2026-12-08',
    expiresAt: '2026-12-15',
    status: 'rejected',
    approvedByName: null,
    uses: 0,
    discountGiven: 0,
  },
];

export class MockPromosRepository implements PromosRepository {
  private platformRows = [...platform];
  private vendorRows = [...vendor];
  private next = 1;

  async list(): Promise<Promo[]> {
    return this.platformRows;
  }

  async save(draft: PromoDraft): Promise<void> {
    const row: Promo = {
      id: draft.id ?? `demo-new-${this.next++}`,
      code: draft.code.trim(),
      appliesTo: draft.appliesTo,
      discountType: draft.discountType,
      value:
        draft.discountType === 'free_delivery'
          ? null
          : draft.discountType === 'fixed'
            ? piasters(draft.value)
            : Number(draft.value.trim()),
      maxDiscount: piasters(draft.maxDiscount),
      totalLimit: draft.totalLimit.trim() === '' ? null : Number(draft.totalLimit),
      startsAt: draft.startDay,
      expiresAt: draft.endDay,
      reuseMode: draft.reuseMode,
      state: 'live',
      uses: 0,
      discountGiven: 0,
    };
    const existing = this.platformRows.some((one) => one.id === row.id);
    this.platformRows = existing
      ? this.platformRows.map((one) =>
          one.id === row.id ? { ...row, uses: one.uses, discountGiven: one.discountGiven } : one,
        )
      : [row, ...this.platformRows];
  }

  async setActive(id: string, active: boolean): Promise<void> {
    this.platformRows = this.platformRows.map((one) =>
      one.id === id ? { ...one, state: active ? 'live' : 'off' } : one,
    );
  }

  async listVendor(): Promise<VendorPromo[]> {
    // the ones waiting on a decision first, as 0142 orders them
    return [...this.vendorRows].sort(
      (a, b) => Number(b.status === 'pending') - Number(a.status === 'pending'),
    );
  }

  async approve(id: string): Promise<void> {
    this.vendorRows = this.vendorRows.map((one) =>
      one.id === id && one.status === 'pending'
        ? { ...one, status: 'active', approvedByName: 'Marketak' }
        : one,
    );
  }

  async reject(id: string): Promise<void> {
    this.vendorRows = this.vendorRows.map((one) =>
      one.id === id && one.status === 'pending'
        ? { ...one, status: 'rejected', approvedByName: null }
        : one,
    );
  }
}
