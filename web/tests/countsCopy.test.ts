import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { arBoardPlain } from '../src/i18n/ar-board-plain.ts';
import { enBoardPlain } from '../src/i18n/en-board-plain.ts';
import {
  boardLead,
  dispatchLead,
  dispatchPeak,
  dispatchWaiting,
  heldCount,
  qualityLead,
  refusalLead,
  refusalTop,
  countNoun,
  settleLead,
  stuckLead,
} from '../src/features/admin-ops/domain/counts-copy.ts';
import { vendorBoardLead } from '../src/features/orders/presentation/plain-vendor-board.ts';

type Vars = Record<string, string | number>;
const reader = (dict: Record<string, string>) => (key: string, vars?: Vars) =>
  (dict[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? `{${name}}`));

const ar = reader({ ...arCountsPlural, ...arBoardPlain });
const en = reader({ ...enCountsPlural, ...enBoardPlain });

/** The five counts where a plural branch changes: zero, one, two, three to ten, eleven and up. */
const BOUNDARIES = [0, 1, 2, 3, 11];

test('the stuck sentence reads right at every plural boundary in Arabic', () => {
  const expected: Record<number, string> = {
    0: '0 طلبات واقفة. ولا واحد مستني المحل، ولا واحد مستني الطيار، ولا واحد مستني العميل.',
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
    0: '0 orders are stuck. None are waiting on the vendor, none are waiting on the rider, none are waiting on the customer.',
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
    0: '0 جزء مستني طيار دلوقتي. أطولهم مستني 12.4 دقيقة من وقت ما بقى جاهز.',
    1: 'جزء واحد مستني طيار دلوقتي. أطولهم مستني 12.4 دقيقة من وقت ما بقى جاهز.',
    2: 'جزئين مستنيين طيار دلوقتي. أطولهم مستني 12.4 دقيقة من وقت ما بقى جاهز.',
    3: '3 أجزاء مستنية طيار دلوقتي. أطولهم مستني 12.4 دقيقة من وقت ما بقى جاهز.',
    11: '11 جزء مستني طيار دلوقتي. أطولهم مستني 12.4 دقيقة من وقت ما بقى جاهز.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchWaiting(ar, 'ar', count, '12.4 دقيقة'), expected[count], `waiting at ${count}`);
  }
});

test('the dispatch waiting sentence reads right at every plural boundary in English', () => {
  const expected: Record<number, string> = {
    0: '0 parts are waiting for a rider right now. The longest has waited 12.4 min since it was ready.',
    1: '1 part is waiting for a rider right now. The longest has waited 12.4 min since it was ready.',
    2: '2 parts are waiting for a rider right now. The longest has waited 12.4 min since it was ready.',
    3: '3 parts are waiting for a rider right now. The longest has waited 12.4 min since it was ready.',
    11: '11 parts are waiting for a rider right now. The longest has waited 12.4 min since it was ready.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchWaiting(en, 'en', count, '12.4 min'), expected[count], `waiting at ${count}`);
  }
});

test('the peak hour sentence reads right at every plural boundary in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'أزحم ساعة: 21:00، فيها 0 جزء.',
    1: 'أزحم ساعة: 21:00، فيها جزء واحد.',
    2: 'أزحم ساعة: 21:00، فيها جزئين.',
    3: 'أزحم ساعة: 21:00، فيها 3 أجزاء.',
    11: 'أزحم ساعة: 21:00، فيها 11 جزء.',
  };
  const expectedEn: Record<number, string> = {
    0: 'Busiest hour: 21:00, with 0 parts.',
    1: 'Busiest hour: 21:00, with 1 part.',
    2: 'Busiest hour: 21:00, with 2 parts.',
    3: 'Busiest hour: 21:00, with 3 parts.',
    11: 'Busiest hour: 21:00, with 11 parts.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchPeak(ar, 'ar', '21:00', count), expectedAr[count], `peak ar at ${count}`);
    assert.equal(dispatchPeak(en, 'en', '21:00', count), expectedEn[count], `peak en at ${count}`);
  }
});

test('the held orders note reads right at every plural boundary in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'فيه 0 طلب معلّق، ومش داخل في الأرقام دي.',
    1: 'فيه طلب واحد معلّق، ومش داخل في الأرقام دي.',
    2: 'فيه طلبين معلقين، ومش داخلين في الأرقام دي.',
    3: 'فيه 3 طلبات معلقة، ومش داخلة في الأرقام دي.',
    11: 'فيه 11 طلب معلّق، ومش داخل في الأرقام دي.',
  };
  const expectedEn: Record<number, string> = {
    0: 'Held orders: 0. They are left out of these figures.',
    1: 'Held order: 1. It is left out of these figures.',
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
    0: '0 طلب اترفض عند الباب. لسه ماركتك ليها 1,200 ج.م عند المحلات، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    1: 'طلب واحد اترفض عند الباب. لسه ماركتك ليها 1,200 ج.م عند المحلات، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    2: 'طلبين اترفضوا عند الباب. لسه ماركتك ليها 1,200 ج.م عند المحلات، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    3: '3 طلبات اترفضت عند الباب. لسه ماركتك ليها 1,200 ج.م عند المحلات، واتدفع 300 ج.م للمحلات على أكل اترفض.',
    11: '11 طلب اترفض عند الباب. لسه ماركتك ليها 1,200 ج.م عند المحلات، واتدفع 300 ج.م للمحلات على أكل اترفض.',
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
    assert.ok(key in arCountsPlural || key in arBoardPlain, `missing Arabic copy for ${key}`);
    assert.ok(key in enCountsPlural || key in enBoardPlain, `missing English copy for ${key}`);
  }
});

test('the dispatch lead counts both numbers correctly in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'وصل 0 جزء، و0 لسه من غير طيار.',
    1: 'وصل جزء واحد، وواحد لسه من غير طيار.',
    2: 'وصل جزئين، واتنين لسه من غير طيار.',
    3: 'وصل 3 أجزاء، و3 لسه من غير طيار.',
    11: 'وصل 11 جزء، و11 لسه من غير طيار.',
  };
  const expectedEn: Record<number, string> = {
    0: '0 parts came in, and 0 are still waiting for a rider.',
    1: '1 part came in, and 1 is still waiting for a rider.',
    2: '2 parts came in, and 2 are still waiting for a rider.',
    3: '3 parts came in, and 3 are still waiting for a rider.',
    11: '11 parts came in, and 11 are still waiting for a rider.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(dispatchLead(ar, 'ar', count, count), expectedAr[count], `dispatch lead ar at ${count}`);
    assert.equal(dispatchLead(en, 'en', count, count), expectedEn[count], `dispatch lead en at ${count}`);
  }
});

test('the quality lead counts both numbers correctly in both languages', () => {
  const expectedAr: Record<number, string> = {
    0: 'اتبعت للمحلات 0 طلب، ورفضوا 0 طلب، يعني 27.3%.',
    1: 'اتبعت للمحلات طلب واحد، ورفضوا طلب واحد، يعني 27.3%.',
    2: 'اتبعت للمحلات طلبين، ورفضوا طلبين، يعني 27.3%.',
    3: 'اتبعت للمحلات 3 طلبات، ورفضوا 3 طلبات، يعني 27.3%.',
    11: 'اتبعت للمحلات 11 طلب، ورفضوا 11 طلب، يعني 27.3%.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(qualityLead(ar, 'ar', count, count, '27.3%'), expectedAr[count], `quality ar at ${count}`);
  }
  assert.equal(qualityLead(en, 'en', 1, 1, '27.3%'), 'Vendors were sent 1 order and turned down 1 order, 27.3%.');
  assert.equal(qualityLead(en, 'en', 11, 3, '27.3%'), 'Vendors were sent 11 orders and turned down 3 orders, 27.3%.');
});

test('the board lead agrees with the open count in both languages', () => {
  const stages = [{ code: 'placed', count: 3 }];
  const expectedAr: Record<number, string> = {
    0: '0 طلب شغّال: 3 طلبات جديدة.',
    1: 'طلب شغّال واحد: 3 طلبات جديدة.',
    2: 'طلبين شغالين: 3 طلبات جديدة.',
    3: '3 طلبات شغالة: 3 طلبات جديدة.',
    11: '11 طلب شغّال: 3 طلبات جديدة.',
  };
  for (const count of BOUNDARIES) {
    assert.equal(boardLead(ar, 'ar', count, stages), expectedAr[count], `board ar at ${count}`);
  }
  assert.equal(boardLead(en, 'en', 1, stages), '1 order working: 3 new.');
  assert.equal(boardLead(en, 'en', 3, stages), '3 orders working: 3 new.');
});

const egpAr = (piasters: number) => `${piasters / 100} ج.م`;
const egpEn = (piasters: number) => `EGP ${piasters / 100}`;

test('the settlement sentence agrees on both counts, including mixed ones', () => {
  const arVendor = (all: number, waiting: number) =>
    settleLead(ar, 'ar', 'vendor', { outstanding: 50000, all, waiting }, egpAr);
  assert.equal(
    arVendor(1, 1),
    'ماركتك مديونة للمحلات بـ 500 ج.م تمن أكل. محل واحد، منهم محل واحد لسه ليه فلوس.',
  );
  assert.equal(
    arVendor(11, 3),
    'ماركتك مديونة للمحلات بـ 500 ج.م تمن أكل. 11 محل، منهم 3 محلات لسه ليهم فلوس.',
  );
  assert.equal(
    arVendor(3, 11),
    'ماركتك مديونة للمحلات بـ 500 ج.م تمن أكل. 3 محلات، منهم 11 محل لسه ليهم فلوس.',
  );
  assert.equal(
    arVendor(0, 0),
    'ماركتك مديونة للمحلات بـ 500 ج.م تمن أكل. 0 محل، منهم 0 محل لسه ليهم فلوس.',
  );
  assert.equal(
    settleLead(ar, 'ar', 'rider', { outstanding: 50000, all: 2, waiting: 1 }, egpAr),
    'الطيارين ماسكين 500 ج.م كاش، وده فلوس ماركتك. طيارين، منهم طيار واحد لسه عليه كاش.',
  );
  assert.equal(
    settleLead(en, 'en', 'vendor', { outstanding: 50000, all: 3, waiting: 11 }, egpEn),
    'Marketak owes the vendors EGP 500 for food. Of 3 vendors, 11 vendors are still owed money.',
  );
  assert.equal(
    settleLead(en, 'en', 'rider', { outstanding: 50000, all: 1, waiting: 1 }, egpEn),
    "Riders are holding EGP 500 of cash that is Marketak's money. Of 1 rider, 1 rider still holds cash.",
  );
});

test('every plural key the five widened sentences use exists in both languages', () => {
  const used = new Set<string>();
  const recorder = (key: string, vars?: Vars) => {
    used.add(key);
    return reader({})(key, vars);
  };
  for (const count of BOUNDARIES) {
    dispatchLead(recorder, 'ar', count, count);
    qualityLead(recorder, 'ar', count, count, 'x');
    boardLead(recorder, 'ar', count, [{ code: 'placed', count }]);
  }
  settleLead(recorder, 'ar', 'vendor', { outstanding: 1, all: 3, waiting: 11 }, String);
  settleLead(recorder, 'ar', 'rider', { outstanding: 1, all: 2, waiting: 1 }, String);
  for (const key of used) {
    assert.ok(key in arCountsPlural || key in arBoardPlain, `missing Arabic copy for ${key}`);
    assert.ok(key in enCountsPlural || key in enBoardPlain, `missing English copy for ${key}`);
  }
});

test('the vendor board banner agrees on all three counts in both languages', () => {
  // Composed exactly the way OrdersBoardView composes it: the pipeline picks the
  // key and the vars, and countNoun is the formatter that makes the nouns agree.
  const banner = (
    t: (key: string, vars?: Vars) => string,
    locale: 'ar' | 'en',
    counts: { toAccept: number; preparing: number; ready: number },
  ) => {
    const lead = vendorBoardLead(counts, {
      count: (value) => String(value),
      countNoun: (value, noun) => countNoun(t, locale, value, noun),
    });
    return t(lead.key, lead.vars);
  };
  const expectedAr: Record<number, string> = {
    0: 'عندك 0 مستني قبول، و0 بيتطبخ، و0 جاهز للطيار.',
    1: 'عندك 1 مستني قبول، و1 بيتطبخ، و1 جاهز للطيار.',
    2: 'عندك 2 مستنيين قبول، و2 بيتطبخوا، و2 جاهزين للطيار.',
    3: 'عندك 3 مستنيين قبول، و3 بيتطبخوا، و3 جاهزين للطيار.',
    11: 'عندك 11 مستني قبول، و11 بيتطبخ، و11 جاهز للطيار.',
  };
  for (const count of BOUNDARIES.filter((value) => value > 0)) {
    const got = banner(ar, 'ar', { toAccept: count, preparing: count, ready: count });
    assert.equal(got, expectedAr[count], `vendor banner ar at ${count}`);
  }
  // nothing waiting is its own sentence, chosen by the pipeline, not a zero count
  const quiet = vendorBoardLead(
    { toAccept: 0, preparing: 0, ready: 0 },
    { count: (value) => String(value), countNoun: (value) => String(value) },
  );
  assert.equal(quiet.key, 'vendor.plain.board.leadQuiet');
  assert.equal(
    banner(ar, 'ar', { toAccept: 0, preparing: 1, ready: 3 }),
    'عندك 0 مستني قبول، و1 بيتطبخ، و3 جاهزين للطيار.',
  );
  assert.equal(
    banner(en, 'en', { toAccept: 0, preparing: 1, ready: 3 }),
    'You have 0 orders to accept, 1 order being cooked, and 3 orders ready for the rider.',
  );
  assert.equal(
    banner(en, 'en', { toAccept: 1, preparing: 1, ready: 1 }),
    'You have 1 order to accept, 1 order being cooked, and 1 order ready for the rider.',
  );
  assert.equal(
    banner(en, 'en', { toAccept: 11, preparing: 2, ready: 3 }),
    'You have 11 orders to accept, 2 orders being cooked, and 3 orders ready for the rider.',
  );
});
