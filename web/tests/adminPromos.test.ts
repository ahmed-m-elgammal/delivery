import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arPromos } from '../src/i18n/ar-promos.ts';
import { enPromos } from '../src/i18n/en-promos.ts';
import {
  FAILURE_CODES,
  draftToFields,
  emptyDraft,
  failureFor,
  filterPromos,
  poundsToPiasters,
  promoToDraft,
  subtitleKey,
  validateDraft,
  type Promo,
  listState,
  toolbarCreate,
} from '../src/features/admin-promos/domain/promos.ts';
import { parsePromo } from '../src/features/admin-promos/data/promos-repository.ts';

const draft = { ...emptyDraft('2026-12-10'), code: 'WELCOME10', value: '10' };

test('pounds convert to whole piasters and reject extra decimals', () => {
  assert.equal(poundsToPiasters('12.5'), 1250);
  assert.equal(poundsToPiasters('0.07'), 7);
  assert.equal(poundsToPiasters('1.234'), null);
  assert.equal(poundsToPiasters('-3'), null);
  assert.equal(poundsToPiasters(''), null);
});

test('validateDraft names the first problem', () => {
  assert.equal(validateDraft(draft), null);
  assert.equal(validateDraft({ ...draft, code: 'a b' }), 'promo_code_invalid');
  assert.equal(validateDraft({ ...draft, value: '101' }), 'promo_value_invalid');
  assert.equal(validateDraft({ ...draft, discountType: 'fixed', value: '0' }), 'promo_value_invalid');
  assert.equal(validateDraft({ ...draft, maxDiscount: '0' }), 'promo_max_discount_invalid');
  assert.equal(validateDraft({ ...draft, totalLimit: '1.5' }), 'promo_limit_invalid');
  assert.equal(validateDraft({ ...draft, endDay: '2026-12-01' }), 'promo_dates_invalid');
  assert.equal(validateDraft({ ...draft, discountType: 'free_delivery', value: '' }), null);
});

test('draftToFields sends piasters and whole Cairo days', () => {
  const fixed = draftToFields({ ...draft, discountType: 'fixed', value: '25', maxDiscount: '', totalLimit: '50' });
  assert.equal(fixed.value, 2500);
  assert.equal(fixed.total_limit, 50);
  assert.equal(fixed.max_discount, null);
  const percent = draftToFields({ ...draft, maxDiscount: '30.5' });
  assert.equal(percent.value, 10);
  assert.equal(percent.max_discount, 3050);
  // winter Cairo is UTC+2: midnight of the first day is 22:00 UTC the day before
  assert.equal(percent.starts_at, '2026-12-09T22:00:00.000Z');
  assert.equal(percent.expires_at, '2027-01-08T22:00:00.000Z');
  const free = draftToFields({ ...draft, discountType: 'free_delivery', appliesTo: 'products', value: '5' });
  assert.equal(free.value, null);
  assert.equal(free.applies_to, 'delivery_fee');
});

const base: Promo = {
  id: 'p1', code: 'A1B', appliesTo: 'both', discountType: 'fixed', value: 2500, maxDiscount: null,
  totalLimit: null, startsAt: '2026-12-09T22:00:00.000Z', expiresAt: '2027-01-08T22:00:00.000Z',
  reuseMode: 'single_use', state: 'live', uses: 0, discountGiven: 0,
};

test('editing round-trips a promo through the form', () => {
  const back = promoToDraft(base);
  assert.equal(back.value, '25');
  assert.equal(back.startDay, '2026-12-10');
  assert.equal(back.endDay, '2027-01-08');
  assert.equal(draftToFields(back).expires_at, base.expiresAt);
});

test('filters split live from off', () => {
  const rows = [base, { ...base, id: 'p2', state: 'off' as const }, { ...base, id: 'p3', state: 'ended' as const }];
  assert.deepEqual(filterPromos(rows, 'live').map((p) => p.id), ['p1']);
  assert.deepEqual(filterPromos(rows, 'off').map((p) => p.id), ['p2']);
  assert.equal(filterPromos(rows, 'all').length, 3);
});

test('parsePromo reads the list row and numeric strings', () => {
  const promo = parsePromo({ ...base, value: '2500', maxDiscount: null, uses: 3, discountGiven: '7500' });
  assert.equal(promo.value, 2500);
  assert.equal(promo.maxDiscount, null);
  assert.equal(promo.discountGiven, 7500);
});

test('server errors map to typed failures', () => {
  assert.equal(failureFor({ message: 'admin_promos:promo_code_taken' }), 'promo_code_taken');
  assert.equal(failureFor({ message: 'admin_promos:something_new' }), 'failed');
  assert.equal(failureFor({ code: '42501', message: 'denied' }), 'not_admin');
  assert.equal(failureFor(null), 'failed');
});

test('every failure has copy in both languages', () => {
  for (const code of FAILURE_CODES) {
    assert.ok(arPromos[`adminPromos.error.${code}`], `ar ${code}`);
    assert.ok(enPromos[`adminPromos.error.${code}`], `en ${code}`);
  }
  assert.deepEqual(Object.keys(arPromos).sort(), Object.keys(enPromos).sort());
});

test('an empty code asks for a code, a malformed one states the format', () => {
  const base = { ...emptyDraft('2026-12-10'), code: 'WELCOME10', value: '10' };
  assert.equal(validateDraft({ ...base, code: '' }), 'promo_code_required');
  assert.equal(validateDraft({ ...base, code: '   ' }), 'promo_code_required');
  assert.equal(validateDraft({ ...base, code: 'x' }), 'promo_code_invalid');
  assert.equal(validateDraft(base), null);
});

test('an empty screen does not print a zero count', () => {
  assert.equal(subtitleKey(0), 'adminPromos.subtitleEmpty');
  assert.equal(subtitleKey(1), 'adminPromos.subtitle');
  assert.equal(subtitleKey(30), 'adminPromos.subtitle');
});

test('a build with no backend says so instead of blaming the save', async () => {
  const { emptyPromosRepository } = await import('../src/features/admin-promos/data/promos-repository.ts');
  await assert.rejects(
    () => emptyPromosRepository.save({} as never),
    (error: { code?: string }) => error.code === 'no_backend',
  );
  await assert.rejects(
    () => emptyPromosRepository.setActive('x', false),
    (error: { code?: string }) => error.code === 'no_backend',
  );
});

test('a filter that matches nothing is not an empty screen', () => {
  assert.equal(listState(0, 0), 'empty');
  assert.equal(listState(1, 0), 'noMatch');
  assert.equal(listState(1, 1), 'rows');
  assert.equal(listState(30, 0), 'noMatch');
});

test('the toolbar keeps its create action unless the empty state carries it', () => {
  assert.equal(toolbarCreate(0), false);
  assert.equal(toolbarCreate(1), true);
  assert.equal(toolbarCreate(30), true);
});
