// One place the money screen turns a server number into words: money and
// counts keep Western digits through the shared formatters.
import { formatCount, formatDecimal, formatMoney } from '@/lib/format';
import { countNoun } from '../../admin-ops/domain/counts-copy';
import type { PlainFormat } from './plain-analytics';

type Translate = (key: string, vars?: Record<string, string | number>) => string;
type Locale = 'ar' | 'en';

export function moneyText(piasters: number, t: Translate, locale: Locale): string {
  return formatMoney(piasters, locale, t('common.egp'));
}

export function countText(value: number, locale: Locale): string {
  return formatCount(value, locale);
}

/** The percent formatter the change badges use. */
export function percentFormat(t: Translate, locale: Locale): (value: number) => string {
  return (value) => t('admin.analytics.percent', { value: formatDecimal(value, locale) });
}

/** The formatter set the plain-language sentences use. */
export function plainFormat(t: Translate, locale: Locale): PlainFormat {
  return {
    money: (piasters) => moneyText(piasters, t, locale),
    count: (value) => countText(value, locale),
    countNoun: (value, noun) => countNoun(t, locale, value, noun),
  };
}
