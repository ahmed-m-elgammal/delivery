import type { SubmitOfferInput, VendorOffersRepository } from './vendor-offers-repository.ts';
import type { VendorOffer } from '../domain/vendor-offer.ts';

/**
 * A build with no Supabase config: the screen still works and still says what
 * it would do, so the copy and the flow can be read without a backend. Nothing
 * here is ever read by the app.
 */
export function createFixtureVendorOffersRepository(): VendorOffersRepository {
  const rows: VendorOffer[] = [];
  return {
    async listMine() {
      return [...rows];
    },
    async submit(input: SubmitOfferInput) {
      const id = `fixture-${rows.length + 1}`;
      rows.unshift({
        id,
        labelEn: input.labelEn,
        labelAr: input.labelAr,
        startsAt: input.startsAt,
        endsAt: input.endsAt,
        status: 'pending',
        reviewNote: '',
      });
      return id;
    },
  };
}
