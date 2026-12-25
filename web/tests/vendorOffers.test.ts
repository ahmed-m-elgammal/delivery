// The offers screen: a shop writes what it is offering, an admin reviews it, and
// only an approved claim inside its window reaches a customer (0341).
//
// Holds down: what the screen refuses before it sends, the exact arguments
// submit_vendor_offer is called with, that a refusal keeps the function's own
// code, and how a row is read into the three states a vendor has to understand -
// waiting, live, and rejected with the reviewer's words.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  MAX_LABEL_LENGTH,
  isoFromLocal,
  localFromIso,
  offerFailureFor,
  offerProblem,
  offerState,
  parseOfferRow,
} from '../src/features/vendor-offers/domain/vendor-offer.ts';
import {
  VendorOffersError,
  createSupabaseVendorOffersRepository,
} from '../src/features/vendor-offers/data/vendor-offers-repository.ts';

const VENDOR = 'fb340000-0000-4000-8000-00000000000a';
const NOW = new Date('2026-12-26T12:00:00.000Z');

function fakeClient(
  onRpc: (name: string, args: Record<string, unknown>) => { data: unknown; error: { message: string } | null },
  rows: Record<string, unknown>[] = [],
): SupabaseClient {
  return {
    rpc: async (name: string, args: Record<string, unknown>) => onRpc(name, args),
    from: () => ({
      select: () => ({
        eq: () => ({
          order: async () => ({ data: rows, error: null }),
        }),
      }),
    }),
  } as unknown as SupabaseClient;
}

test('an offer needs both languages, and each side short enough for a card', () => {
  assert.equal(offerProblem({ labelEn: '20% off', labelAr: 'خصم 20%', startsAt: '2026-12-26T10:00:00.000Z', endsAt: '2026-12-27T10:00:00.000Z' }, NOW), null);
  assert.equal(offerProblem({ labelEn: '20% off', labelAr: '', startsAt: '2026-12-26T10:00:00.000Z', endsAt: '2026-12-27T10:00:00.000Z' }, NOW), 'labelNeedsBothLanguages');
  assert.equal(offerProblem({ labelEn: '   ', labelAr: 'خصم', startsAt: '2026-12-26T10:00:00.000Z', endsAt: '2026-12-27T10:00:00.000Z' }, NOW), 'labelNeedsBothLanguages');
  const long = 'x'.repeat(MAX_LABEL_LENGTH + 1);
  assert.equal(offerProblem({ labelEn: long, labelAr: 'خصم', startsAt: '2026-12-26T10:00:00.000Z', endsAt: '2026-12-27T10:00:00.000Z' }, NOW), 'labelTooLong');
});

test('a window has to run forward, and cannot be one that already ended', () => {
  assert.equal(offerProblem({ labelEn: 'a', labelAr: 'ب', startsAt: '2026-12-27T10:00:00.000Z', endsAt: '2026-12-26T10:00:00.000Z' }, NOW), 'invalidWindow');
  assert.equal(offerProblem({ labelEn: 'a', labelAr: 'ب', startsAt: '2026-12-26T10:00:00.000Z', endsAt: '2026-12-26T10:00:00.000Z' }, NOW), 'invalidWindow');
  assert.equal(offerProblem({ labelEn: 'a', labelAr: 'ب', startsAt: '2026-12-25T10:00:00.000Z', endsAt: '2026-12-26T11:00:00.000Z' }, NOW), 'alreadyOver');
});

test("the function's refusals keep their own names", () => {
  assert.equal(offerFailureFor('offer:not_your_vendor'), 'notYourVendor');
  assert.equal(offerFailureFor('offer:one_live_offer_per_shop'), 'oneLiveOfferPerShop');
  assert.equal(offerFailureFor('offer:label_needs_both_languages'), 'labelNeedsBothLanguages');
  assert.equal(offerFailureFor('offer:already_over'), 'alreadyOver');
  // anything that is not one of ours is a plain failure, never a raw message
  assert.equal(offerFailureFor('permission denied for table vendor_offers'), 'failed');
  assert.equal(offerFailureFor(''), 'failed');
});

test('where an offer stands, for the shop that wrote it', () => {
  const base = { id: 'o1', labelEn: 'a', labelAr: 'ب', startsAt: '2026-12-26T10:00:00.000Z', endsAt: '2026-12-27T10:00:00.000Z', reviewNote: '' };
  assert.equal(offerState({ ...base, status: 'pending' }, NOW), 'pending');
  assert.equal(offerState({ ...base, status: 'approved' }, NOW), 'live');
  // approved but past its end: the rail has stopped drawing it, so the dashboard
  // must not keep calling it live
  assert.equal(offerState({ ...base, status: 'approved', endsAt: '2026-12-26T11:00:00.000Z' }, NOW), 'ended');
  assert.equal(offerState({ ...base, status: 'rejected', reviewNote: 'Too vague' }, NOW), 'rejected');
});

test('a row is read defensively, and a rejection keeps the note', () => {
  const offer = parseOfferRow({
    id: 'o1',
    label: { ar: 'خصم 20%', en: '20% off' },
    starts_at: '2026-12-26T10:00:00+00:00',
    ends_at: '2026-12-27T10:00:00+00:00',
    status: 'rejected',
    review_note: 'Say what the discount is on.',
  });
  assert.equal(offer.labelEn, '20% off');
  assert.equal(offer.labelAr, 'خصم 20%');
  assert.equal(offer.status, 'rejected');
  assert.equal(offer.reviewNote, 'Say what the discount is on.');
  // a row with nothing in it does not throw and does not invent a status
  const blank = parseOfferRow({});
  assert.equal(blank.status, 'pending');
  assert.equal(blank.labelEn, '');
});

test('submit calls submit_vendor_offer with the trimmed label and the window', async () => {
  let seen: { name: string; args: Record<string, unknown> } | null = null;
  const client = fakeClient((name, args) => {
    seen = { name, args };
    return { data: 'new-offer-id', error: null };
  });
  const repository = createSupabaseVendorOffersRepository(client);
  const id = await repository.submit({
    vendorId: VENDOR,
    labelEn: '  20% off the menu  ',
    labelAr: '  خصم 20% على المنيو ',
    startsAt: '2026-12-26T10:00:00.000Z',
    endsAt: '2026-12-27T10:00:00.000Z',
  });
  assert.equal(id, 'new-offer-id');
  assert.equal(seen?.name, 'submit_vendor_offer');
  assert.deepEqual(seen?.args, {
    p_vendor_id: VENDOR,
    p_label: { ar: 'خصم 20% على المنيو', en: '20% off the menu' },
    p_starts_at: '2026-12-26T10:00:00.000Z',
    p_ends_at: '2026-12-27T10:00:00.000Z',
  });
});

test('a refusal from the function arrives as its code, not as server text', async () => {
  const client = fakeClient(() => ({
    data: null,
    error: { message: 'offer:one_live_offer_per_shop' },
  }));
  const repository = createSupabaseVendorOffersRepository(client);
  await assert.rejects(
    () =>
      repository.submit({
        vendorId: VENDOR,
        labelEn: 'a',
        labelAr: 'ب',
        startsAt: '2026-12-26T10:00:00.000Z',
        endsAt: '2026-12-27T10:00:00.000Z',
      }),
    (error: unknown) =>
      error instanceof VendorOffersError && error.code === 'oneLiveOfferPerShop',
  );
});

test("the list reads the shop's own rows, every status", async () => {
  const client = fakeClient(
    () => ({ data: null, error: null }),
    [
      { id: 'o2', label: { ar: 'عرض', en: 'Deal' }, starts_at: '2026-12-26T10:00:00+00:00', ends_at: '2026-12-27T10:00:00+00:00', status: 'pending', review_note: null },
      { id: 'o1', label: { ar: 'قديم', en: 'Old' }, starts_at: '2026-12-20T10:00:00+00:00', ends_at: '2026-12-21T10:00:00+00:00', status: 'rejected', review_note: 'Too vague' },
    ],
  );
  const repository = createSupabaseVendorOffersRepository(client);
  const offers = await repository.listMine(VENDOR);
  assert.deepEqual(offers.map((offer) => offer.id), ['o2', 'o1']);
  assert.deepEqual(offers.map((offer) => offer.status), ['pending', 'rejected']);
});

test('a dashboard date field becomes an instant, and back', () => {
  const iso = isoFromLocal('2026-12-27T21:30');
  assert.ok(iso.endsWith('Z'));
  assert.equal(localFromIso(iso), '2026-12-27T21:30');
  assert.equal(isoFromLocal('not a date'), '');
  assert.equal(localFromIso(''), '');
});
