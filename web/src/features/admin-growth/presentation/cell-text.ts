// One place the growth tables turn a server number into words: money and
// shares keep Western digits through the shared formatters, and a null rate
// reads as "no data", never as zero.
import { formatAmountFromPiasters, formatDecimal } from '@/lib/format';

type Translate = (key: string, vars?: Record<string, string | number>) => string;
type Locale = 'ar' | 'en';

export function moneyText(piasters: number, t: Translate, locale: Locale): string {
  return t('admin.growth.egp', { value: formatAmountFromPiasters(piasters, locale) });
}

export function rateText(value: number | null, t: Translate, locale: Locale): string {
  if (value === null) return t('admin.growth.noValue');
  return t('admin.growth.percent', { value: formatDecimal(value, locale) });
}

export function countText(value: number, locale: Locale): string {
  return formatDecimal(value, locale);
}
