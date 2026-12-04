// One place the operations tables turn a server number into words: minutes and
// shares keep Western digits through the shared formatter, and a null measure
// reads as "no data", never as zero.
import { formatDecimal } from '@/lib/format';

type Translate = (key: string, vars?: Record<string, string | number>) => string;
type Locale = 'ar' | 'en';

export function minutesText(value: number | null, t: Translate, locale: Locale): string {
  if (value === null) return t('admin.ops.noValue');
  return t('admin.ops.minutes', { value: formatDecimal(value, locale) });
}

export function percentText(value: number | null, t: Translate, locale: Locale): string {
  if (value === null) return t('admin.ops.noValue');
  return t('admin.ops.percent', { value: formatDecimal(value, locale) });
}
