// The demo build's promos: the fixture list, with the same rules the server
// enforces, so the screen moves the way it will move in the live build (a new
// code lands as a draft, a draft goes to pending, a live code goes back to
// draft).
import type { Promo } from '../domain/promos';
import { promoDay, switchDirection } from '../domain/promos';
import type { NewPromoArgs, VendorPromosRepository } from './vendor-promos-repository';
import { PROMOS } from './fixtures';

const KINDS: Record<string, Promo['kind']> = {
  percent: 'percent',
  fixed: 'fixed',
  free_delivery: 'delivery',
};

export class MockVendorPromosRepository implements VendorPromosRepository {
  private promos: Promo[] = PROMOS.map((promo) => ({ ...promo }));
  private next = 1;

  async list(_branchId: string): Promise<Promo[]> {
    return this.promos.map((promo) => ({ ...promo }));
  }

  async setActive(promoId: string, active: boolean): Promise<void> {
    this.promos = this.promos.map((promo) => {
      if (promo.id !== promoId) return promo;
      if (switchDirection(promo) !== active) return promo;
      if (active) return { ...promo, status: 'pending' };
      return { ...promo, status: 'draft', approvedBy: null };
    });
  }

  async create(_branchId: string, fields: NewPromoArgs): Promise<void> {
    this.promos = [
      {
        id: `new-${this.next++}`,
        code: fields.p_code,
        kind: KINDS[fields.p_discount_type] ?? 'fixed',
        value: Number(fields.p_value ?? 0),
        status: 'draft',
        approvedBy: null,
        // the Cairo day, the same cast the live path uses, so a Cairo-midnight
        // start never reads as the day before
        startsAt: promoDay(fields.p_starts_at),
        expiresAt: promoDay(fields.p_expires_at),
        redemptions: 0,
      },
      ...this.promos,
    ];
  }
}
