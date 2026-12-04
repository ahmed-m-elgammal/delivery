import { draftToRow, sortOffers, type Offer } from '../domain/offers';
import type { OffersRepository } from './offers-repository';

/** The review build, with no backend: offers live in memory for the session. */
export function createFixtureOffersRepository(): OffersRepository {
  const day = 24 * 60 * 60 * 1000;
  const now = Date.now();
  let offers: Offer[] = [
    {
      id: 'offer-1',
      titleAr: 'عرض جديد: خصم 10%',
      titleEn: 'New offer: 10% off',
      bodyAr: 'استخدم الكود في أول طلب ووفّر في أكلك.',
      bodyEn: 'Use the code on your first order and save on your food.',
      promoCode: 'WELCOME10',
      startsAt: new Date(now - day).toISOString(),
      endsAt: new Date(now + 6 * day).toISOString(),
      isActive: true,
    },
    {
      id: 'offer-2',
      titleAr: 'توصيل مجاني',
      titleEn: 'Free delivery',
      bodyAr: 'توصيل مجاني على كل الطلبات في عطلة الأسبوع.',
      bodyEn: 'Free delivery on every order this weekend.',
      promoCode: 'FREEDEL',
      startsAt: new Date(now - 20 * day).toISOString(),
      endsAt: new Date(now - 13 * day).toISOString(),
      isActive: true,
    },
  ];
  let next = 3;

  return {
    async list() {
      return sortOffers(offers);
    },
    async save(draft) {
      const row = draftToRow(draft);
      const offer: Offer = {
        id: draft.id ?? `offer-${next++}`,
        titleAr: row.title.ar,
        titleEn: row.title.en,
        bodyAr: row.body.ar,
        bodyEn: row.body.en,
        promoCode: row.promo_code,
        startsAt: row.starts_at,
        endsAt: row.ends_at,
        isActive: row.is_active,
      };
      offers = draft.id ? offers.map((o) => (o.id === offer.id ? offer : o)) : [...offers, offer];
      return offer;
    },
    async setActive(id, isActive) {
      offers = offers.map((o) => (o.id === id ? { ...o, isActive } : o));
    },
    async remove(id) {
      offers = offers.filter((o) => o.id !== id);
    },
  };
}
