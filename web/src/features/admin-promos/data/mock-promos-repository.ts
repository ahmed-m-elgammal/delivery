// The demo build's admin promos. The queue is the half of this feature anyone
// would show someone, and it cannot be shown at all against an empty list, so
// the demo carries two platform codes and five vendor submissions: one waiting,
// one already live, one refused, one delivery-shaped and one whose last day
// passed. The rules are the server's, not a friendly version of them - a save
// is checked against 0067's admin_promo_check and its unique code, a row's
// state is derived from its switch and its days, only a waiting row can be
// decided, and a vendor code that is delivery-shaped or already expired is
// refused the way admin_approve_vendor_promo refuses it (0142). A demo that
// accepted what the live build refuses would teach a flow the app does not have.
import { addDays, cairoDayIso, cairoDayStart } from '../../hours/domain/hours.ts';
import {
  draftToFields,
  validateDraft,
  type Promo,
  type PromoDraft,
  type PromoState,
  type VendorPromo,
} from '../domain/promos.ts';
import { PromosError, type PromosRepository } from './promos-repository.ts';

/** Who the demo records as the admin behind a decision. 0142 stores the admin's
 *  id and joins users.display_name, so this is a person, never the product. */
export const DEMO_ADMIN_NAME = 'Nour Adel';

/** The demo's days hang off today, so a queue shown next month still has a live
 *  code in it rather than a page of ended ones. */
const TODAY = cairoDayIso(Date.now());

/** A Cairo day as the instant the server stores: that day's midnight. */
const day = (isoDay: string): string => new Date(cairoDayStart(isoDay)).toISOString();
/** The exclusive end: the midnight after the last inclusive day. */
const dayAfter = (isoDay: string): string => day(addDays(isoDay, 1));

/**
 * 0067 derives what a row shows: a switched-off code is off, an active code
 * whose first day has not come is scheduled, an active code past its last day
 * has ended, and anything else is live. The mock derives it the same way
 * instead of writing 'live' on save, which is where the demo used to disagree
 * with the live build the moment someone picked a future start day.
 */
export function stateOf(
  active: boolean,
  startsAt: string,
  expiresAt: string,
  now: number = Date.now(),
): PromoState {
  if (!active) return 'off';
  if (now < Date.parse(startsAt)) return 'scheduled';
  if (now >= Date.parse(expiresAt)) return 'ended';
  return 'live';
}

/** The row as the mock keeps it: the server's switch, not the derived state. */
type PlatformRow = Omit<Promo, 'state'> & { active: boolean };

const platform: PlatformRow[] = [
  {
    id: 'demo-platform-1',
    code: 'WELCOME10',
    appliesTo: 'products',
    discountType: 'percent',
    value: 10,
    maxDiscount: 5000,
    totalLimit: 200,
    startsAt: day(addDays(TODAY, -7)),
    expiresAt: dayAfter(addDays(TODAY, 23)),
    reuseMode: 'single_use',
    active: true,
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
    startsAt: day(addDays(TODAY, -7)),
    expiresAt: dayAfter(addDays(TODAY, 53)),
    reuseMode: 'reusable_until_expiry',
    active: false,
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
    startsAt: day(TODAY),
    expiresAt: dayAfter(addDays(TODAY, 14)),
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
    startsAt: day(addDays(TODAY, -6)),
    expiresAt: dayAfter(addDays(TODAY, 12)),
    status: 'active',
    approvedByName: DEMO_ADMIN_NAME,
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
    startsAt: day(TODAY),
    expiresAt: dayAfter(addDays(TODAY, 7)),
    status: 'rejected',
    approvedByName: null,
    uses: 0,
    discountGiven: 0,
  },
  {
    // delivery-shaped, so approving it is the refusal 0142 raises
    id: 'demo-vendor-4',
    code: 'FREEDELV',
    vendorName: { ar: 'بقالة النور', en: 'Al Nour Grocery' },
    appliesTo: 'delivery_fee',
    discountType: 'free_delivery',
    value: null,
    maxDiscount: null,
    totalLimit: null,
    startsAt: day(addDays(TODAY, -3)),
    expiresAt: dayAfter(addDays(TODAY, 22)),
    status: 'pending',
    approvedByName: null,
    uses: 0,
    discountGiven: 0,
  },
  {
    // still waiting, and its last day went by while it waited
    id: 'demo-vendor-5',
    code: 'OLDCODE',
    vendorName: { ar: 'كافيه الياسمين', en: 'Jasmine Cafe' },
    appliesTo: 'products',
    discountType: 'percent',
    value: 20,
    maxDiscount: null,
    totalLimit: null,
    startsAt: day(addDays(TODAY, -37)),
    expiresAt: dayAfter(addDays(TODAY, -18)),
    status: 'pending',
    approvedByName: null,
    uses: 0,
    discountGiven: 0,
  },
];

export class MockPromosRepository implements PromosRepository {
  private platformRows = [...platform];
  private vendorRows = [...vendor];
  private next = 1;

  /** The server's list shape: state derived, never stored. */
  private show(row: PlatformRow): Promo {
    const { active, ...rest } = row;
    return { ...rest, state: stateOf(active, row.startsAt, row.expiresAt) };
  }

  async list(): Promise<Promo[]> {
    // a copy: a caller sorting or slicing the page must not reorder the store
    return this.platformRows.map((row) => this.show(row));
  }

  async save(draft: PromoDraft): Promise<void> {
    // 0067 checks every field again behind the form, and so does this: the demo
    // must not store a row the live build would refuse.
    const problem = validateDraft(draft);
    if (problem) throw new PromosError(problem);

    const fields = draftToFields(draft);
    const existing = draft.id
      ? this.platformRows.find((row) => row.id === draft.id)
      : undefined;
    if (draft.id && !existing) throw new PromosError('promo_not_found');

    // the code index is on upper(code), over every source, not just the platform's
    const taken = [...this.platformRows, ...this.vendorRows].some(
      (row) => row.id !== draft.id && row.code.toUpperCase() === fields.code.toUpperCase(),
    );
    if (taken) throw new PromosError('promo_code_taken');

    const row: PlatformRow = {
      id: draft.id ?? `demo-new-${this.next++}`,
      code: fields.code,
      appliesTo: fields.applies_to,
      discountType: fields.discount_type,
      value: fields.value,
      maxDiscount: fields.max_discount,
      totalLimit: fields.total_limit,
      startsAt: fields.starts_at,
      expiresAt: fields.expires_at,
      reuseMode: fields.reuse_mode,
      // an edit keeps the switch and the takings; a new code starts active, as
      // admin_create_promo writes it
      active: existing ? existing.active : true,
      uses: existing ? existing.uses : 0,
      discountGiven: existing ? existing.discountGiven : 0,
    };
    this.platformRows = existing
      ? this.platformRows.map((one) => (one.id === row.id ? row : one))
      : [row, ...this.platformRows];
  }

  async setActive(id: string, active: boolean): Promise<void> {
    const row = this.platformRows.find((one) => one.id === id);
    if (!row) throw new PromosError('promo_not_found');
    // 0067 refuses to switch on a code that has already ended
    if (active && Date.now() >= Date.parse(row.expiresAt)) throw new PromosError('promo_expired');
    this.platformRows = this.platformRows.map((one) =>
      one.id === id ? { ...one, active } : one,
    );
  }

  async listVendor(): Promise<VendorPromo[]> {
    // the ones waiting on a decision first, as 0142 orders them
    return [...this.vendorRows].sort(
      (a, b) => Number(b.status === 'pending') - Number(a.status === 'pending'),
    );
  }

  /** The row a decision is about, or the reason there cannot be one (0142). */
  private waiting(id: string): VendorPromo {
    const row = this.vendorRows.find((one) => one.id === id);
    if (!row) throw new PromosError('promo_not_found');
    if (row.status !== 'pending') throw new PromosError('promo_not_pending');
    return row;
  }

  async approve(id: string): Promise<void> {
    const row = this.waiting(id);
    // products-only: the delivery half of a vendor code has no booking behind it
    if (row.appliesTo !== 'products' || row.discountType === 'free_delivery') {
      throw new PromosError('promo_products_only');
    }
    // nothing would honour an expired code, so approving it would show a live
    // code that prices nothing
    if (Date.now() >= Date.parse(row.expiresAt)) throw new PromosError('promo_expired');
    this.vendorRows = this.vendorRows.map((one) =>
      one.id === id ? { ...one, status: 'active', approvedByName: DEMO_ADMIN_NAME } : one,
    );
  }

  async reject(id: string): Promise<void> {
    this.waiting(id);
    this.vendorRows = this.vendorRows.map((one) =>
      one.id === id ? { ...one, status: 'rejected', approvedByName: null } : one,
    );
  }
}
