import assert from 'node:assert/strict';
import { test } from 'node:test';
import { formatDay } from '../src/lib/format.ts';
import { arOffers } from '../src/i18n/ar-offers.ts';
import { enOffers } from '../src/i18n/en-offers.ts';
import {
  draftToRow,
  emptyDraft,
  failureFor,
  offerState,
  offerToDraft,
  sortOffers,
  validateDraft,
  type Offer,
  type OfferDraft,
} from '../src/features/admin-offers/domain/offers.ts';

const good: OfferDraft = {
  ...emptyDraft('2026-12-06'),
  titleAr: 'عرض',
  titleEn: 'Offer',
  bodyAr: 'نص',
  bodyEn: 'Text',
  promoCode: 'WELCOME10',
  endDay: '2026-12-08',
};

test('a complete draft is valid', () => {
  assert.equal(validateDraft(good), null);
});

test('both languages are required for title and text', () => {
  assert.equal(validateDraft({ ...good, titleAr: ' ' }), 'title_missing');
  assert.equal(validateDraft({ ...good, bodyEn: '' }), 'body_missing');
});

test('length limits match the table checks', () => {
  assert.equal(validateDraft({ ...good, titleEn: 'x'.repeat(81) }), 'title_long');
  assert.equal(validateDraft({ ...good, bodyAr: 'x'.repeat(301) }), 'body_long');
  assert.equal(validateDraft({ ...good, titleEn: 'x'.repeat(80) }), null);
});

test('the promo code is optional but cannot hold spaces', () => {
  assert.equal(validateDraft({ ...good, promoCode: '' }), null);
  assert.equal(validateDraft({ ...good, promoCode: 'no spaces' }), 'code_invalid');
  assert.equal(validateDraft({ ...good, promoCode: 'ab' }), 'code_invalid');
});

test('the last day cannot be before the first', () => {
  assert.equal(validateDraft({ ...good, endDay: '2026-12-05' }), 'dates_invalid');
  assert.equal(validateDraft({ ...good, endDay: '2026-12-06' }), null);
});

test('the row ends at the midnight after the last day, Cairo time', () => {
  const row = draftToRow(good);
  // Cairo is UTC+2 in December
  assert.equal(row.starts_at, '2026-12-05T22:00:00.000Z');
  assert.equal(row.ends_at, '2026-12-08T22:00:00.000Z');
  assert.deepEqual(row.title, { ar: 'عرض', en: 'Offer' });
  assert.equal(row.promo_code, 'WELCOME10');
});

test('a blank code is written as null', () => {
  assert.equal(draftToRow({ ...good, promoCode: '  ' }).promo_code, null);
});

test('editing reads the same days back that were written', () => {
  const row = draftToRow(good);
  const offer: Offer = {
    id: 'o1',
    titleAr: row.title.ar,
    titleEn: row.title.en,
    bodyAr: row.body.ar,
    bodyEn: row.body.en,
    promoCode: row.promo_code,
    startsAt: row.starts_at,
    endsAt: row.ends_at,
    isActive: true,
  };
  const draft = offerToDraft(offer);
  assert.equal(draft.startDay, '2026-12-06');
  assert.equal(draft.endDay, '2026-12-08');
  assert.equal(draft.id, 'o1');
});

const base: Offer = {
  id: 'o1',
  titleAr: 'ع',
  titleEn: 'E',
  bodyAr: 'ن',
  bodyEn: 'T',
  promoCode: null,
  startsAt: '2026-12-05T22:00:00.000Z',
  endsAt: '2026-12-08T22:00:00.000Z',
  isActive: true,
};

test('state: scheduled, live, ended and off', () => {
  const at = (iso: string) => Date.parse(iso);
  assert.equal(offerState(base, at('2026-12-05T21:59:00Z')), 'scheduled');
  assert.equal(offerState(base, at('2026-12-06T10:00:00Z')), 'live');
  assert.equal(offerState(base, at('2026-12-08T22:00:00Z')), 'ended');
  assert.equal(offerState({ ...base, isActive: false }, at('2026-12-06T10:00:00Z')), 'off');
});

test('offers sort newest start first', () => {
  const older = { ...base, id: 'old', startsAt: '2026-11-01T00:00:00.000Z' };
  assert.deepEqual(sortOffers([older, base]).map((o) => o.id), ['o1', 'old']);
});

test('database refusals map to a line the screen can translate', () => {
  assert.equal(failureFor('42501'), 'not_allowed');
  assert.equal(failureFor('23514'), 'dates_invalid');
  assert.equal(failureFor(undefined), 'failed');
});

test('Arabic and English carry the same offer keys', () => {
  assert.deepEqual(Object.keys(arOffers).sort(), Object.keys(enOffers).sort());
});

test('Arabic offer copy uses Western digits only', () => {
  const arabicIndic = /[\u0660-\u0669]/;
  for (const value of Object.values(arOffers)) assert.equal(arabicIndic.test(value), false);
});

test('a day in Arabic reads with Western digits', () => {
  const arabicIndic = /[\u0660-\u0669]/;
  assert.equal(arabicIndic.test(formatDay('2026-12-06', 'ar')), false);
});

test('typed Arabic-Indic digits are stored as Western digits', () => {
  const row = draftToRow({
    ...good,
    titleAr: 'خصم ١٠٪',
    titleEn: 'Save ۲۰%',
    bodyAr: 'من ٣ إلى ٥ ديسمبر',
    bodyEn: 'Code 123',
  });
  assert.equal(row.title.ar, 'خصم 10٪');
  assert.equal(row.title.en, 'Save 20%');
  assert.equal(row.body.ar, 'من 3 إلى 5 ديسمبر');
  assert.equal(row.body.en, 'Code 123');
});
