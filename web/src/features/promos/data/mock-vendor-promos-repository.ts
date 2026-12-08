// The demo build's promos: the fixture list, with the same rule the server
// enforces, so the switch on the screen moves the way it will move in the live
// build (a draft goes to pending, a live code goes back to draft).
import type { Promo } from '../domain/promos';
import { switchDirection } from '../domain/promos';
import type { VendorPromosRepository } from './vendor-promos-repository';
import { PROMOS } from './fixtures';

export class MockVendorPromosRepository implements VendorPromosRepository {
  private promos: Promo[] = PROMOS.map((promo) => ({ ...promo }));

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
}
