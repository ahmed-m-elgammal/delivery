import assert from 'node:assert/strict';
import { test } from 'node:test';
import { countStates, filterOffers, OFFER_FILTERS } from '../src/features/admin-offers/presentation/offer-rows.ts';
import type { Offer } from '../src/features/admin-offers/domain/offers.ts';
import { givenTotal, usesTotal, waitingVendors } from '../src/features/admin-promos/presentation/promo-tables.ts';
import type { Promo, VendorPromo } from '../src/features/admin-promos/domain/promos.ts';
import {
  approvalKind,
  APPROVAL_FILTERS,
  changeKeys,
  countKinds,
  filterApprovals,
  sheetTitle,
} from '../src/features/menu-approvals/presentation/approval-rows.ts';
import type { PendingEdit } from '../src/features/menu-approvals/domain/approvals.ts';
import { demoAdminsState } from '../src/features/admin-admins/presentation/demo-admins-state.ts';
import { isolate } from '../src/features/admin-admins/presentation/bidi.ts';
import { DEMO_ADMINS } from '../src/features/admin-admins/data/demo-admins.ts';


const day = 24 * 60 * 60 * 1000;
const NOW = Date.UTC(2026, 11, 15, 12, 0, 0);

const offer = (id: string, startsInDays: number, endsInDays: number, isActive = true): Offer => ({
  id,
  titleAr: 'عرض',
  titleEn: 'Offer',
  bodyAr: 'نص',
  bodyEn: 'Text',
  promoCode: null,
  startsAt: new Date(NOW + startsInDays * day).toISOString(),
  endsAt: new Date(NOW + endsInDays * day).toISOString(),
  isActive,
});

const OFFERS: Offer[] = [
  offer('live', -2, 3),
  offer('scheduled', 2, 6),
  offer('ended', -20, -13),
  offer('off', -2, 3, false),
];

const promo = (id: string, uses: number, discountGiven: number): Promo => ({
  id,
  code: id.toUpperCase(),
  appliesTo: 'products',
  discountType: 'percent',
  value: 10,
  maxDiscount: 5000,
  totalLimit: null,
  startsAt: new Date(NOW - day).toISOString(),
  expiresAt: new Date(NOW + day).toISOString(),
  reuseMode: 'single_use',
  state: 'live',
  uses,
  discountGiven,
});

const vendorPromo = (id: string, status: VendorPromo['status']): VendorPromo => ({
  id,
  code: id.toUpperCase(),
  vendorId: 'v1',
  vendorName: { ar: 'محل', en: 'Shop' },
  appliesTo: 'products',
  discountType: 'percent',
  value: 10,
  maxDiscount: null,
  totalLimit: null,
  startsAt: new Date(NOW - day).toISOString(),
  expiresAt: new Date(NOW + day).toISOString(),
  status,
  approvedByName: null,
  uses: 0,
  discountGiven: 0,
});

const edit = (id: string, over: Partial<PendingEdit> = {}): PendingEdit => ({
  id,
  kind: 'change',
  catalog: null,
  changes: [],
  renameTo: null,
  moveToCategory: null,
  archive: false,
  preparation: null,
  optionGroups: null,
  optionsProblem: null,
  vendorId: 'v1',
  vendorName: { ar: 'محل', en: 'Shop' },
  name: { ar: 'طبق', en: 'Dish' },
  category: { ar: 'رئيسي', en: 'Main' },
  variants: [],
  photoKey: null,
  submittedAt: new Date(NOW).toISOString(),
  ...over,
});

const priceChange = {
  label: null,
  oldPricePiasters: null,
  groupName: null,
  optionName: null,
  newPricePiasters: 4500,
  available: null,
} as const;

const EDITS: PendingEdit[] = [
  edit('new-item', { kind: 'new' }),
  edit('price-up', { changes: [priceChange as PendingEdit['changes'][number]] }),
  edit('archived', { archive: true }),
  edit('broken-choices', { optionsProblem: 'unreadable', optionGroups: [] }),
  edit('quiet', {}),
];


test('the offers tiles and the offers filter agree with each other', async () => {
  const offers = OFFERS;
  const now = NOW;
  const counts = countStates(offers, now);
  assert.equal(counts.all, offers.length);
  const sum = OFFER_FILTERS.filter((f) => f !== 'all').reduce((total, f) => total + counts[f], 0);
  assert.equal(sum, offers.length, 'every offer stands in exactly one state');
  for (const filter of OFFER_FILTERS) {
    assert.equal(filterOffers(offers, filter, now).length, counts[filter], `filter ${filter}`);
  }
  assert.equal(filterOffers(offers, 'all', now), offers);
});

test('the promo totals are the sum of the rows, and the queue counts only waiting codes', async () => {
  const platform = [promo('a', 3, 1500), promo('b', 4, 2500)];
  const vendor = [vendorPromo('v1', 'pending'), vendorPromo('v2', 'active'), vendorPromo('v3', 'pending')];
  assert.equal(usesTotal(platform), platform.reduce((sum, promo) => sum + promo.uses, 0));
  assert.equal(givenTotal(platform), platform.reduce((sum, promo) => sum + promo.discountGiven, 0));
  assert.equal(waitingVendors(vendor), vendor.filter((code) => code.status === 'pending').length);
  assert.equal(waitingVendors(vendor), 2);
});

test('the approval kinds partition the queue, and a broken proposal is its own kind', async () => {
  const edits = EDITS;
  const counts = countKinds(edits);
  assert.equal(counts.all, edits.length);
  const sum = APPROVAL_FILTERS.filter((f) => f !== 'all').reduce((total, f) => total + counts[f], 0);
  assert.equal(sum, edits.length);
  for (const filter of APPROVAL_FILTERS) {
    assert.equal(filterApprovals(edits, filter).length, counts[filter], `filter ${filter}`);
  }
  const broken = edits.filter((edit) => edit.optionsProblem);
  assert.equal(broken.length, 1);
  for (const edit of broken) assert.equal(approvalKind(edit), 'broken');
  assert.ok(filterApprovals(edits, 'change').every((edit) => !edit.optionsProblem));
});

test('every approval row says what changes, and the sheet title falls back to the id', async () => {
  const edits = EDITS;
  for (const edit of edits) {
    assert.ok(changeKeys(edit).length >= 1, `${edit.id} says nothing about what changes`);
    assert.ok(changeKeys(edit).every((key) => key.startsWith('approvals.row.')), `${edit.id} key shape`);
  }
  const fresh = edits.find((edit) => edit.kind === 'new');
  if (fresh) assert.deepEqual(changeKeys(fresh), ['approvals.row.newItem']);
  assert.equal(sheetTitle(edits[0]!, ''), edits[0]!.id);
  assert.equal(sheetTitle(edits[0]!, 'Shish Tawook'), 'Shish Tawook');
});

test('the demo admins screen is ready, and its counts are its rows', () => {
  const state = demoAdminsState();
  assert.equal(state.status, 'ready');
  assert.equal(state.admins.length, DEMO_ADMINS.length);
  assert.equal(state.admins.filter((row) => row.status === 'approved').length,
    DEMO_ADMINS.filter((row) => row.status === 'approved').length);
  assert.equal(state.admins.filter((row) => row.lastSignInAt === null).length,
    DEMO_ADMINS.filter((row) => row.lastSignInAt === null).length);
});

test('a latin value dropped into an Arabic sentence keeps its own direction', () => {
  const wrapped = isolate('ops@marketak.test');
  assert.equal(wrapped, '\u2068ops@marketak.test\u2069');
  assert.ok(wrapped.startsWith('\u2068') && wrapped.endsWith('\u2069'));
  assert.ok(isolate('').length === 2, 'an empty value still closes its isolate');
});
