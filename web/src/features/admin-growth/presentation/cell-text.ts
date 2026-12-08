// One place the growth tables turn a server number into words: money and
// shares keep Western digits through the shared formatters, and a null rate
// reads as "no data", never as zero.
import { formatDecimal, formatPlural, formatMoney } from '@/lib/format';
import type { PlainFormat } from './plain-text';

type Translate = (key: string, vars?: Record<string, string | number>) => string;
type Locale = 'ar' | 'en';

export function moneyText(piasters: number, t: Translate, locale: Locale): string {
  return formatMoney(piasters, locale, t('common.egp'));
}

export function rateText(value: number | null, t: Translate, locale: Locale): string {
  if (value === null) return t('admin.growth.noValue');
  return t('admin.growth.percent', { value: formatDecimal(value, locale) });
}

export function countText(value: number, locale: Locale): string {
  return formatDecimal(value, locale);
}

/** The percent formatter the change badges use. */
export function percentFormat(t: Translate, locale: Locale): (value: number) => string {
  return (value) => t('admin.growth.percent', { value: formatDecimal(value, locale) });
}

/** The noun keys the trend sentence counts, so a count never lands on a
 *  singular noun in either language. */
const TREND_NOUNS = {
  order: 'admin.counts.noun.order',
  customer: 'admin.counts.noun.customer',
  customerNew: 'admin.counts.noun.customerNew',
  day: 'admin.counts.noun.day',
  use: 'admin.counts.noun.use',
  vendor: 'admin.counts.noun.vendor',
} as const;

/** The formatter set the plain-language sentences use. */
export function plainFormat(t: Translate, locale: Locale): PlainFormat {
  return {
    money: (piasters) => moneyText(piasters, t, locale),
    rate: (value) => rateText(value, t, locale),
    count: (value) => countText(value, locale),
    countNoun: (value, noun) => {
      const prefix = TREND_NOUNS[noun];
      return formatPlural(value, locale, t, {
        one: `${prefix}.one`,
        two: `${prefix}.two`,
        few: `${prefix}.few`,
        many: `${prefix}.many`,
      });
    },
  };
}
