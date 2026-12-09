// The English copy the assertions look for, read from the dashboard's own
// translation files. A wording change updates the test instead of breaking it,
// and a key that disappears fails here by name instead of matching nothing.
import { en } from '../../web/src/i18n/en.ts';
import { enAuth } from '../../web/src/i18n/en-auth.ts';
import { enAdmin } from '../../web/src/i18n/en-admin.ts';
import { enSettings } from '../../web/src/i18n/en-settings.ts';
import { enMoney } from '../../web/src/i18n/en-money.ts';
import { enAdminOrderSearch } from '../../web/src/i18n/en-adminordersearch.ts';

const dictionary: Record<string, string> = {
  ...en,
  ...enAuth,
  ...enAdmin,
  ...enSettings,
  ...enMoney,
  ...enAdminOrderSearch,
};

/** The English text for a translation key. Throws when the key is gone. */
export function t(key: string, vars?: Record<string, string | number>): string {
  const raw = dictionary[key];
  if (raw === undefined) throw new Error(`no English copy for ${key}`);
  if (!vars) return raw;
  return raw.replace(/\{(\w+)\}/g, (whole, name: string) =>
    Object.prototype.hasOwnProperty.call(vars, name) ? String(vars[name]) : whole,
  );
}

/**
 * Piasters out of the money a screen prints ("25.00 EGP", "1,250.50 EGP").
 * The screen's number is the thing under test, so it is read off the page
 * rather than recomputed from the database.
 */
export function piastersFromText(text: string): number | null {
  const unit = t('common.egp');
  const pattern = new RegExp(`([0-9][0-9,]*(?:\\.[0-9]+)?)\\s*${unit}`);
  const match = pattern.exec(text);
  if (!match) return null;
  return Math.round(Number(match[1].replace(/,/g, '')) * 100);
}
