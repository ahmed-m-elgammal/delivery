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
const listComma = (locale: Locale) => (locale === 'ar' ? '، ' : ', ');

export type StuckCounts = { stuck: number; vendor: number; rider: number; customer: number };

export function stuckLead(t: T, locale: Locale, counts: StuckCounts): string {
  const clause = (who: 'vendor' | 'rider' | 'customer') =>
    formatPlural(counts[who], locale, t, keys(`admin.opsplain.stuck.clause.${who}`));
  const parts = [clause('vendor'), clause('rider'), clause('customer')].join(listComma(locale));
  return `${formatPlural(counts.stuck, locale, t, keys('admin.opsplain.stuck.lead'))} ${parts}.`;
}

export function dispatchWaiting(t: T, locale: Locale, count: number, longest: string): string {
  return formatPlural(count, locale, t, keys('admin.opsplain.dispatch.waiting'), { longest });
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
