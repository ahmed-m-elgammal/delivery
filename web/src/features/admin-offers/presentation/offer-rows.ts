// The offers list as rows: how many offers stand in each state right now, and
// which ones a filter shows. Pure, so the counting is tested without a browser.
import { offerState, type Offer, type OfferState } from '../domain/offers.ts';

export type OfferFilter = 'all' | OfferState;

export const OFFER_FILTERS: OfferFilter[] = ['all', 'live', 'scheduled', 'ended', 'off'];

/** Where every offer stands at one instant, so a screen's tiles and its rows agree. */
export function countStates(offers: Offer[], nowMs: number): Record<OfferFilter, number> {
  const counts: Record<OfferFilter, number> = {
    all: offers.length,
    live: 0,
    scheduled: 0,
    ended: 0,
    off: 0,
  };
  for (const offer of offers) counts[offerState(offer, nowMs)] += 1;
  return counts;
}

export function filterOffers(offers: Offer[], filter: OfferFilter, nowMs: number): Offer[] {
  if (filter === 'all') return offers;
  return offers.filter((offer) => offerState(offer, nowMs) === filter);
}
