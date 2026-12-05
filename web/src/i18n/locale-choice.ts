/**
 * Which language a page opens in, as plain data so the rule can be tested
 * without a browser. The link decides, then the reader's stored choice, then
 * Arabic, which is the product's default.
 *
 * The language travels in `?lang=`, which is how a shared link carries it, and
 * is stored, which is how it survives a page that has no parameter on it.
 */
export type Locale = 'ar' | 'en';

export const LOCALE_STORAGE_KEY = 'marketak.vendor.locale';
export const DEFAULT_LOCALE: Locale = 'ar';

export function isLocale(value: string | null): value is Locale {
  return value === 'ar' || value === 'en';
}

/** `search` is a `window.location.search` shape, with or without its `?`. */
export function resolveLocale(search: string, stored: string | null): Locale {
  const fromQuery = new URLSearchParams(search).get('lang');
  if (isLocale(fromQuery)) return fromQuery;
  return isLocale(stored) ? stored : DEFAULT_LOCALE;
}

/**
 * The query string with the chosen language written into it, keeping whatever
 * else the screen carried. A reader who switches to English gets an address
 * that reloads, bookmarks and shares as English.
 */
export function localeInSearch(search: string, locale: Locale): string {
  const params = new URLSearchParams(search);
  params.set('lang', locale);
  return `?${params.toString()}`;
}
