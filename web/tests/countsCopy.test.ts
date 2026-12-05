import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import {
  dispatchPeak,
  dispatchWaiting,
  heldCount,
  refusalLead,
  refusalTop,
  stuckLead,
} from '../src/features/admin-ops/domain/counts-copy.ts';

type Vars = Record<string, string | number>;
const reader = (dict: Record<string, string>) => (key: string, vars?: Vars) =>
  (dict[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? `{${name}}`));

const ar = reader(arCountsPlural);
const en = reader(enCountsPlural);

/** The five counts where a plural branch changes: zero, one, two, three to ten, eleven and up. */
const BOUNDARIES = [0, 1, 2, 3, 11];

test('the stuck sentence reads right at every plural boundary in Arabic', () => {
  const expected: Record<number, string> = {
    0: '0 طلب واقف. 0 مستني المحل، 0 مستني الطيار، 0 مستني العميل.',
    1: 'طلب واحد واقف. واحد مستني المحل، واحد مستني الطيار، واحد مستني العميل.',
    2: 'طلبين واقفين. اتنين مستنيين المحل، اتنين مستنيين الطيار، اتنين مستنيين العميل.',
    3: '3 طلبات واقفة. 3 مستنيين المحل، 3 مستنيين الطيار، 3 مستنيين العميل.',
    11: '11 طلب واقف. 11 مستني المحل، 11 مستني الطيار، 11 مستني العميل.',
  };
  for (const count of BOUNDARIES) {
    const got = stuckLead(ar, 'ar', { stuck: count, vendor: count, rider: count, customer: count });
    assert.equal(got, expected[count], `stuck lead at ${count}`);
  }
});

test('the stuck sentence reads right at every plural boundary in English', () => {
  const expected: Record<number, string> = {
    0: '0 orders are stuck. 0 are waiting on the vendor, 0 are waiting on the rider, 0 are waiting on the customer.',
    1: '1 order is stuck. 1 is waiting on the vendor, 1 is waiting on the rider, 1 is waiting on the customer.',
    2: '2 orders are stuck. 2 are waiting on the vendor, 2 are waiting on the rider, 2 are waiting on the customer.',
    3: '3 orders are stuck. 3 are waiting on the vendor, 3 are waiting on the rider, 3 are waiting on the customer.',
    11: '11 orders are stuck. 11 are waiting on the vendor, 11 are waiting on the rider, 11 are waiting on the customer.',
  };
  for (const count of BOUNDARIES) {
    const got = stuckLead(en, 'en', { stuck: count, vendor: count, rider: count, customer: count });
    assert.equal(got, expected[count], `stuck lead at ${count}`);
  }
});

test('the dispatch waiting sentence reads right at every plural boundary in Arabic', () => {
  const expected: Record<number, string> = {
    0: '0 طلب مستني طيار دلوقتي. أطولهم مستني 12.4 دقيقة.',
    1: 'طلب واحد مستني طيار دلوقتي. أطولهم مستني 12.4 دقيقة.',
    2: 'طلبين مستنيين طيار دلوقتي. أطولهم مستني 12.4 دقيقة.',
    3: '3 طلبات مستنية طيار دلوقتي. أطولهم مستني 12.4 دقيقة.',
    11: '11 طلب مستني طيار دلوقتي. أطولهم مستني 12.4 دقيقة.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchWaiting(ar, 'ar', count, '12.4 دقيقة'), expected[count], `waiting at ${count}`);
  }
});

test('the dispatch waiting sentence reads right at every plural boundary in English', () => {
  const expected: Record<number, string> = {
    0: '0 orders are waiting for a rider right now. The longest has waited 12.4 min.',
    1: '1 order is waiting for a rider right now. The longest has waited 12.4 min.',
    2: '2 orders are waiting for a rider right now. The longest has waited 12.4 min.',
    3: '3 orders are waiting for a rider right now. The longest has waited 12.4 min.',
    11: '11 orders are waiting for a rider right now. The longest has waited 12.4 min.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchWaiting(en, 'en', count, '12.4 min'), expected[count], `waiting at ${count}`);
  }
});

test('the peak hour sentence reads right at every plural boundary in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'أزحم ساعة: 21:00، فيها 0 طلب.',
    1: 'أزحم ساعة: 21:00، فيها طلب واحد.',
    2: 'أزحم ساعة: 21:00، فيها طلبين.',
    3: 'أزحم ساعة: 21:00، فيها 3 طلبات.',
    11: 'أزحم ساعة: 21:00، فيها 11 طلب.',
  };
  const expectedEn: Record<number, string> = {
    0: 'Busiest hour: 21:00, with 0 orders.',
    1: 'Busiest hour: 21:00, with 1 order.',
    2: 'Busiest hour: 21:00, with 2 orders.',
    3: 'Busiest hour: 21:00, with 3 orders.',
    11: 'Busiest hour: 21:00, with 11 orders.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchPeak(ar, 'ar', '21:00', count), expectedAr[count], `peak ar at ${count}`);
    assert.equal(dispatchPeak(en, 'en', '21:00', count), expectedEn[count], `peak en at ${count}`);
  }
});

test('the held orders note reads right at every plural boundary in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'فيه 0 طلب معلّق، ومش داخلين في الأرقام دي.',
    1: 'فيه طلب واحد معلّق، ومش داخل في الأرقام دي.',
    2: 'فيه طلبين معلقين، ومش داخلين في الأرقام دي.',
    3: 'فيه 3 طلبات معلقة، ومش داخلة في الأرقام دي.',
    11: 'فيه 11 طلب معلّق، ومش داخلين في الأرقام دي.',
  };
  const expectedEn: Record<number, string> = {
    0: 'Held orders: 0. They are left out of these figures.',
    1: 'Held orders: 1. They are left out of these figures.',
    2: 'Held orders: 2. They are left out of these figures.',
    3: 'Held orders: 3. They are left out of these figures.',
    11: 'Held orders: 11. They are left out of these figures.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(heldCount(ar, 'ar', count), expectedAr[count], `held ar at ${count}`);
    assert.equal(heldCount(en, 'en', count), expectedEn[count], `held en at ${count}`);
  }
});

test('the refusal sentence reads right at every plural boundary in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: '0 طلب اترفض عند الباب. لسه 1,200 ج.م مستحقة لمرتكت، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    1: 'طلب واحد اترفض عند الباب. لسه 1,200 ج.م مستحقة لمرتكت، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    2: 'طلبين اترفضوا عند الباب. لسه 1,200 ج.م مستحقة لمرتكت، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    3: '3 طلبات اترفضت عند الباب. لسه 1,200 ج.م مستحقة لمرتكت، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    11: '11 طلب اترفض عند الباب. لسه 1,200 ج.م مستحقة لمرتكت، واتدفع 300 ج.م للمحلات على أكل اترفض.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(refusalLead(ar, 'ar', count, '1,200 ج.م', '300 ج.م'), expectedAr[count], `refusal ar at ${count}`);
  }
  assert.match(refusalLead(en, 'en', 1, 'EGP 1,200', 'EGP 300'), /^1 order was refused/);
  assert.match(refusalLead(en, 'en', 2, 'EGP 1,200', 'EGP 300'), /^2 orders were refused/);
});

test('the biggest customer line reads right at every plural boundary in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'أكبر عميل: سارة، 450 ج.م على 0 طلب.',
    1: 'أكبر عميل: سارة، 450 ج.م على طلب واحد.',
    2: 'أكبر عميل: سارة، 450 ج.م على طلبين.',
    3: 'أكبر عميل: سارة، 450 ج.م على 3 طلبات.',
    11: 'أكبر عميل: سارة، 450 ج.م على 11 طلب.',
  };
  for (const count of BOUNDARIES) {
    const got = refusalTop(ar, 'ar', 'customer', { name: 'سارة', value: '450 ج.م', count });
    assert.equal(got, expectedAr[count], `top customer ar at ${count}`);
  }
  assert.equal(
    refusalTop(en, 'en', 'customer', { name: 'Sara', value: 'EGP 450', count: 1 }),
    'Biggest customer: Sara, EGP 450 over 1 order.',
  );
  assert.equal(
    refusalTop(en, 'en', 'rider', { name: 'Omar', value: 'EGP 450', count: 11 }),
    'Biggest rider: Omar, EGP 450 over 11 orders.',
  );
});

test('every plural key a count uses exists in both languages', () => {
  const used = new Set<string>();
  const recorder = (key: string, vars?: Vars) => {
    used.add(key);
    return reader({})(key, vars);
  };
  for (const count of BOUNDARIES) {
    stuckLead(recorder, 'ar', { stuck: count, vendor: count, rider: count, customer: count });
    dispatchWaiting(recorder, 'ar', count, 'x');
    dispatchPeak(recorder, 'ar', 'x', count);
    heldCount(recorder, 'ar', count);
    refusalLead(recorder, 'ar', count, 'x', 'y');
    refusalTop(recorder, 'ar', 'customer', { name: 'n', value: 'v', count });
    refusalTop(recorder, 'ar', 'rider', { name: 'n', value: 'v', count });
  }
  for (const key of used) {
    assert.ok(key in arCountsPlural, `missing Arabic copy for ${key}`);
    assert.ok(key in enCountsPlural, `missing English copy for ${key}`);
  }
});
