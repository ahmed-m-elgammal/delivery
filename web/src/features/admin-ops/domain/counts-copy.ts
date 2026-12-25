// The ops screens put a count in front of a noun, and Arabic changes the noun
// with the count: one, two, three to ten, eleven and up each read differently.
// Every sentence here is picked by formatPlural, so no count is glued onto a
// fixed singular. The clauses inside the stuck sentence carry their own counts
// for the same reason: one plural on the leading number leaves the sentence
// half right.
import { formatPlural } from '../../../lib/format.ts';
import type { Locale } from '../../../i18n/locale-choice.ts';

type Vars = Record<string, string | number>;
type T = (key: string, vars?: Vars) => string;
type Keys = { one: string; two: string; few: string; many: string };

const keys = (prefix: string): Keys => ({
  one: `${prefix}.one`,
  two: `${prefix}.two`,
  few: `${prefix}.few`,
  many: `${prefix}.many`,
});

/** The separator between items in a list, per language. */
export const listComma = (locale: Locale) => (locale === 'ar' ? '، ' : ', ');

export type StuckCounts = { stuck: number; vendor: number; rider: number; customer: number };

export function stuckLead(t: T, locale: Locale, counts: StuckCounts): string {
  // A zero inside the sentence reads as a word, not as a bare number: «0 مستني
  // العميل» and "0 are waiting on the customer" reconcile the total but do not
  // read. The tiles keep the bare 0, because there the zero is what adds up.
  // The plural machinery has no zero category, so a `.zero` branch on those keys
  // would never be selected and would look like a fix; the case is taken here.
  const clause = (who: 'vendor' | 'rider' | 'customer') =>
    counts[who] === 0
      ? t(`admin.opsplain.stuck.clause.${who}.zero`)
      : formatPlural(counts[who], locale, t, keys(`admin.opsplain.stuck.clause.${who}`));
  // The vendor clause has to stay first: its English zero form opens the
  // sentence with a capital ('None are waiting on the vendor') while the other
  // two are lower case, so that capital lives in that one key and nowhere else.
  const parts = [clause('vendor'), clause('rider'), clause('customer')].join(listComma(locale));
  // zero takes the plural genitive, the same family as three to ten, so the
  // singular the `many` branch prints would be the same defect one boundary
  // over: «0 طلبات واقفة», not «0 طلب واقف»
  const lead = counts.stuck === 0
    ? t('admin.opsplain.stuck.lead.zero', { count: 0 })
    : formatPlural(counts.stuck, locale, t, keys('admin.opsplain.stuck.lead'));
  return `${lead} ${parts}.`;
}

export function dispatchWaiting(t: T, locale: Locale, count: number, longest: string): string {
  return formatPlural(count, locale, t, keys('admin.opsplain.dispatch.waiting'), { longest });
}

/** A waiting part whose start nobody recorded is counted in words, never as minutes. */
export function dispatchUnmeasured(t: T, locale: Locale, count: number): string {
  return formatPlural(count, locale, t, keys('admin.opsplain.dispatch.unmeasured'));
}

export function dispatchPeak(t: T, locale: Locale, hour: string, count: number): string {
  return formatPlural(count, locale, t, keys('admin.opsplain.dispatch.peak'), { hour });
}

export function refusalLead(t: T, locale: Locale, count: number, owed: string, paid: string): string {
  return formatPlural(count, locale, t, keys('admin.opsplain.refusal.lead'), { owed, paid });
}

export function refusalTop(
  t: T,
  locale: Locale,
  group: 'customer' | 'rider',
  row: { name: string; value: string; count: number },
): string {
  return formatPlural(row.count, locale, t, keys(`admin.opsplain.refusal.top.${group}`), {
    name: row.name,
    value: row.value,
  });
}

export function heldCount(t: T, locale: Locale, count: number): string {
  return formatPlural(count, locale, t, keys('admin.dispatch.held'));
}

/** The nouns a count can be attached to, each with four agreeing forms. */
export const NOUNS = {
  order: 'admin.counts.noun.order',
  part: 'admin.counts.noun.part',
  partWaiting: 'admin.counts.noun.partWaiting',
  orderWaiting: 'admin.counts.noun.orderWaiting',
  orderWorking: 'admin.counts.noun.orderWorking',
  customer: 'admin.counts.noun.customer',
  customerNew: 'admin.counts.noun.customerNew',
  vendor: 'admin.counts.noun.vendor',
  vendorOwing: 'admin.counts.noun.vendorOwing',
  rider: 'admin.counts.noun.rider',
  riderHolding: 'admin.counts.noun.riderHolding',
  orderToAccept: 'admin.counts.noun.orderToAccept',
  orderPreparing: 'admin.counts.noun.orderPreparing',
  orderReady: 'admin.counts.noun.orderReady',
  flaggedGroup: 'admin.counts.noun.flaggedGroup',
  day: 'admin.counts.noun.day',
  lastDays: 'admin.counts.noun.lastDays',
  delivery: 'admin.counts.noun.delivery',
  hour: 'admin.counts.noun.hour',
  refusedOrder: 'admin.counts.noun.refusedOrder',
  item: 'admin.counts.noun.item',
  use: 'admin.counts.noun.use',
  phone: 'admin.counts.noun.phone',
  deadPhone: 'admin.counts.noun.deadPhone',
} as const;

export type Noun = keyof typeof NOUNS;

/** A count with its noun, agreeing: "3 طلبات" / "11 طلب" / "1 order". */
export function countNoun(t: T, locale: Locale, count: number, noun: Noun): string {
  return formatPlural(count, locale, t, keys(NOUNS[noun]));
}

/**
 * The step codes the platform can send, from the seeded status_steps table. A
 * code that is not here is a code the copy has no clause for, and it falls back
 * to the generic one rather than printing a key on the board.
 */
export const STEP_CODES = new Set([
  'placed',
  'accepted',
  'preparing',
  'ready',
  'ready_for_pickup',
  'picked_up',
  'collected',
  'on_the_way',
  'delivered',
  'cancelled',
  'rejected',
]);

/** A count of orders in one step, agreeing at every number: «3 طلبات جاهزة». */
export function stepClause(t: T, locale: Locale, count: number, code: string): string {
  const known = STEP_CODES.has(code) ? code : 'unplaced';
  return formatPlural(count, locale, t, keys(`admin.plain.step.${known}`));
}

export function dispatchLead(t: T, locale: Locale, parts: number, waiting: number): string {
  // the figure is by_hour.parts, one row per part, so the sentence says parts
  return t('admin.opsplain.dispatch.lead', {
    parts: countNoun(t, locale, parts, 'part'),
    waiting: countNoun(t, locale, waiting, 'partWaiting'),
  });
}

export function qualityLead(t: T, locale: Locale, sent: number, rejected: number, rate: string): string {
  return t('admin.opsplain.quality.lead', {
    sent: countNoun(t, locale, sent, 'order'),
    rejected: countNoun(t, locale, rejected, 'order'),
    rate,
  });
}

export function boardLead(
  t: T,
  locale: Locale,
  open: number,
  stages: { code: string; count: number }[],
): string {
  const parts = stages.map((stage) => stepClause(t, locale, stage.count, stage.code)).join(listComma(locale));
  return t('admin.plain.board.lead', { working: countNoun(t, locale, open, 'orderWorking'), parts });
}

/** The two counts in a settlement sentence, each agreeing on its own. */
export function settleLead(
  t: T,
  locale: Locale,
  type: 'vendor' | 'rider',
  counts: { outstanding: number; all: number; waiting: number },
  money: (piasters: number) => string,
): string {
  const allNoun: Noun = type === 'vendor' ? 'vendor' : 'rider';
  const owingNoun: Noun = type === 'vendor' ? 'vendorOwing' : 'riderHolding';
  return t(`admin.money.settle.${type}.lead`, {
    // formatted in this call, not by the caller: the count check has to see a
    // money formatter on the same call that supplies {total}, or a count passed
    // in here would read as money and pass unseen
    total: money(counts.outstanding),
    all: countNoun(t, locale, counts.all, allNoun),
    [type === 'vendor' ? 'owing' : 'holding']: countNoun(t, locale, counts.waiting, owingNoun),
  });
}
