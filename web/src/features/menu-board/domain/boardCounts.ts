// Counts on the board that sit in front of a noun, so Arabic can agree with
// them: one, two, three to ten and eleven and up each take a different noun.
// The bare `{count}` in a sentence would print «3 مستني» and «3 تغيير سعر».
import { formatPlural } from '../../../lib/format.ts';
import type { Locale } from '../../../i18n/locale-choice.ts';

type Vars = Record<string, string | number>;
type T = (key: string, vars?: Vars) => string;

const keys = (prefix: string) => ({
  one: `${prefix}.one`,
  two: `${prefix}.two`,
  few: `${prefix}.few`,
  many: `${prefix}.many`,
});

/** How many of a section's items have a change waiting: "3 items waiting". */
export function waitingCountText(t: T, locale: Locale, count: number): string {
  return formatPlural(count, locale, t, keys('menu.counts.waiting'));
}

/** How many prices one visit sent: "3 price changes sent for approval". */
export function priceChangesText(t: T, locale: Locale, count: number): string {
  return formatPlural(count, locale, t, keys('menu.counts.priceChanges'));
}
