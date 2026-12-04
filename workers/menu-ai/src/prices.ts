// Printed price text to integer piasters, the only money type this repo allows
// (AGENTS.md: integer piasters, never floats). The model copies the printed
// price; this file does the conversion, so no arithmetic ever happens inside a
// language model and 45.5 cannot become 4549.9.

const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';
const EASTERN_INDIC = '۰۱۲۳۴۵۶۷۸۹';

/** Currency words Egyptian menus print, at either end of the price. */
const CURRENCY = /^(?:egp|l\.?e\.?|جنيه|ج\.?م\.?|£)\s*|\s*(?:egp|l\.?e\.?|جنيه|ج\.?م\.?|£)$/gi;

/** Western digits, decimal point, no currency word, no trailing dash. */
function normalize(raw: string): string {
  return raw
    .replace(/[٠-٩]/g, (d) => String(ARABIC_INDIC.indexOf(d)))
    .replace(/[۰-۹]/g, (d) => String(EASTERN_INDIC.indexOf(d)))
    .replace(/[٫]/g, '.')
    .replace(/[٬\u00a0\s]/g, ' ')
    .replace(CURRENCY, '')
    .replace(/\s+/g, '')
    .replace(/\/?-{1,2}$/, '');
}

/**
 * Printed price text as Western digits, everything else left alone. Money is
 * displayed in Western digits in both languages (Ali's call), and Arabic-Indic
 * digits are accepted wherever they come from: a printed ٧٠ becomes "70" here,
 * not at the display layer.
 */
export function westernDigits(raw: string): string {
  return raw
    .replace(/[٠-٩]/g, (d) => String(ARABIC_INDIC.indexOf(d)))
    .replace(/[۰-۹]/g, (d) => String(EASTERN_INDIC.indexOf(d)))
    .replace(/[٫]/g, '.');
}

/**
 * "70" -> 7000, "45.5" -> 4550, "١٠٠" -> 10000, "LE 220" -> 22000,
 * "1,250.00" -> 125000. Anything else, including "", "-" and "سعر" -> null.
 * null is the only answer for "not a price I can read", never a fallback value.
 */
export function priceToPiasters(raw: unknown): number | null {
  if (typeof raw === 'number' && Number.isFinite(raw)) raw = String(raw);
  if (typeof raw !== 'string') return null;
  let text = normalize(raw);
  if (text === '') return null;
  // thousands separators ("1,250.00") versus a decimal comma ("45,5")
  if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(text)) text = text.replace(/,/g, '');
  else if (/^\d+,\d{1,2}$/.test(text)) text = text.replace(',', '.');
  const match = /^(\d+)(?:\.(\d{1,2}))?$/.exec(text);
  if (!match) return null;
  const pounds = Number(match[1]);
  const fraction = (match[2] ?? '').padEnd(2, '0');
  if (!Number.isSafeInteger(pounds)) return null;
  return pounds * 100 + Number(fraction);
}
