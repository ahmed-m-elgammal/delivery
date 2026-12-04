import type { Locale } from '@/i18n';
import { formatAmountFromPiasters, formatCount, formatDecimal } from '@/lib/format';
import type { SettingDefinition, SettingValue } from '../../domain/setting-definitions';

const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';

/**
 * Settings are numbers an admin types and compares, so the whole screen shows
 * Western digits 0-9 in both languages (main, 4 Dec: Western digits). The shared
 * formatters still follow the locale for non-money numbers, so their output is
 * mapped back here rather than changing every other screen.
 */
export function westernDigits(text: string): string {
  return text.replace(/[٠-٩]/g, (digit) => String(ARABIC_INDIC.indexOf(digit)));
}

type Translate = (key: string, vars?: Record<string, string | number>) => string;

/** The visible text of one option of a choice setting. */
export function choiceLabel(
  def: SettingDefinition,
  option: string | number,
  t: Translate,
  locale: Locale,
): string {
  if (typeof option === 'number') return westernDigits(formatCount(option, locale));
  return t(`admin.settings.opt.${def.key}.${option}`);
}

/** A saved value as plain text, for the history list. */
export function valueText(def: SettingDefinition, value: SettingValue, t: Translate, locale: Locale): string {
  if (value === null) return t('admin.settings.notSet');
  if (def.kind === 'bool') return value === true ? t('admin.settings.on') : t('admin.settings.off');
  if (def.kind === 'choice') return choiceLabel(def, value as string | number, t, locale);
  if (def.kind === 'piasters') return `${formatAmountFromPiasters(Number(value), locale)} ${t('common.egp')}`;
  if (def.kind === 'phone') return String(value);
  const text = westernDigits(
    def.kind === 'int' ? formatCount(Number(value), locale) : formatDecimal(Number(value), locale),
  );
  return def.unit === 'none' ? text : `${text} ${t(`admin.settings.unit.${def.unit}`)}`;
}
