'use client';

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import { ar } from './ar';
import { arRefresh } from './ar-refresh';
import { arShell } from './ar-shell';
import { arAdmin } from './ar-admin';
import { arAdmins } from './ar-admins';
import { arAnalytics } from './ar-analytics';
import { arGrowth } from './ar-growth';
import { arAdminOrderSearch } from './ar-adminordersearch';
import { arCharts } from './ar-charts';
import { arPlain } from './ar-plain';
import { arAnalyticsPlain } from './ar-analytics-plain';
import { arVendorPayoutsPlain } from './ar-vendor-payouts-plain';
import { arVendorMenuPlain } from './ar-vendor-menu-plain';
import { arVendorTopBar } from './ar-vendor-topbar';
import { arVendorNotifications } from './ar-vendor-notifications';
import { arBoardPlain } from './ar-board-plain';
import { arOrdersPlain } from './ar-orders-plain';
import { arOrdersDiscount } from './ar-orders-discount';
import { arRidersPlain } from './ar-riders-plain';
import { arCustomersPlain } from './ar-customers-plain';
import { arVendorsPlain } from './ar-vendors-plain';
import { arAudit } from './ar-audit';
import { arMap } from './ar-map';
import { arCountsPlural } from './ar-counts-plural';
import { arPwa } from './ar-pwa';
import { arMoneyInsight } from './ar-moneyinsight';
import { arOps } from './ar-ops';
import { arOpsPlain } from './ar-opsplain';
import { arDispatch } from './ar-dispatch';
import { arNotifications } from './ar-notifications';
import { arOrderSearch } from './ar-ordersearch';
import { arFilters } from './ar-filters';
import { arRefusal } from './ar-refusal';
import { arBasis } from './ar-basis';
import { arSettings } from './ar-settings';
import { arLibrary } from './ar-library';
import { en } from './en';
import { enRefresh } from './en-refresh';
import { enShell } from './en-shell';
import { enAdmin } from './en-admin';
import { enAdmins } from './en-admins';
import { enAnalytics } from './en-analytics';
import { enGrowth } from './en-growth';
import { enAdminOrderSearch } from './en-adminordersearch';
import { enCharts } from './en-charts';
import { enPlain } from './en-plain';
import { enAnalyticsPlain } from './en-analytics-plain';
import { enVendorPayoutsPlain } from './en-vendor-payouts-plain';
import { enVendorMenuPlain } from './en-vendor-menu-plain';
import { enVendorTopBar } from './en-vendor-topbar';
import { enVendorNotifications } from './en-vendor-notifications';
import { enBoardPlain } from './en-board-plain';
import { enOrdersPlain } from './en-orders-plain';
import { enOrdersDiscount } from './en-orders-discount';
import { enRidersPlain } from './en-riders-plain';
import { enCustomersPlain } from './en-customers-plain';
import { enVendorsPlain } from './en-vendors-plain';
import { enAudit } from './en-audit';
import { enMap } from './en-map';
import { enCountsPlural } from './en-counts-plural';
import { enPwa } from './en-pwa';
import { enMoneyInsight } from './en-moneyinsight';
import { enOps } from './en-ops';
import { enOpsPlain } from './en-opsplain';
import { enDispatch } from './en-dispatch';
import { enNotifications } from './en-notifications';
import { enOrderSearch } from './en-ordersearch';
import { enFilters } from './en-filters';
import { enRefusal } from './en-refusal';
import { enBasis } from './en-basis';
import { enSettings } from './en-settings';
import { enLibrary } from './en-library';
import { enLists } from './en-lists';
import { enVendorLogin } from './en-vendor-login';
import { arVendorLogin } from './ar-vendor-login';
import { enVendorReset } from './en-vendor-reset';
import { arVendorReset } from './ar-vendor-reset';
import { enOptions } from './en-options';
import { arLists } from './ar-lists';
import { arOptions } from './ar-options';

import {
  DEFAULT_LOCALE,
  LOCALE_STORAGE_KEY,
  localeInSearch,
  resolveLocale,
  type Locale,
} from './locale-choice';

export type { Locale } from './locale-choice';
export type Dir = 'rtl' | 'ltr';

const dictionaries: Record<Locale, Record<string, string>> = {
  ar: {
    ...ar,
    ...arShell,
    ...arAdmin,
    ...arAdmins,
    ...arSettings,
    ...arRefusal,
    ...arBasis,
    ...arAudit,
    ...arPwa,
    ...arAnalytics,
    ...arOps,
    ...arOpsPlain,
    ...arMoneyInsight,
    ...arDispatch,
    ...arNotifications,
    ...arGrowth,
    ...arCharts,
    ...arPlain,
    ...arAnalyticsPlain,
    ...arVendorPayoutsPlain,
    ...arVendorMenuPlain,
    ...arVendorTopBar,
    ...arVendorNotifications,
    ...arBoardPlain,
    ...arOrdersPlain,
    ...arOrdersDiscount,
    ...arRidersPlain,
    ...arCustomersPlain,
    ...arVendorsPlain,
    ...arOrderSearch,
    ...arFilters,
    ...arAdminOrderSearch,
    ...arMap,
    ...arCountsPlural,
    ...arRefresh,
    ...arLists,
    ...arOptions,
    ...arVendorLogin,
    ...arVendorReset,
    ...arLibrary,
  },
  en: {
    ...en,
    ...enShell,
    ...enAdmin,
    ...enAdmins,
    ...enSettings,
    ...enRefusal,
    ...enBasis,
    ...enAudit,
    ...enPwa,
    ...enAnalytics,
    ...enOps,
    ...enOpsPlain,
    ...enMoneyInsight,
    ...enDispatch,
    ...enNotifications,
    ...enGrowth,
    ...enCharts,
    ...enPlain,
    ...enAnalyticsPlain,
    ...enVendorPayoutsPlain,
    ...enVendorMenuPlain,
    ...enVendorTopBar,
    ...enVendorNotifications,
    ...enBoardPlain,
    ...enOrdersPlain,
    ...enOrdersDiscount,
    ...enRidersPlain,
    ...enCustomersPlain,
    ...enVendorsPlain,
    ...enOrderSearch,
    ...enFilters,
    ...enAdminOrderSearch,
    ...enMap,
    ...enCountsPlural,
    ...enRefresh,
    ...enLists,
    ...enOptions,
    ...enVendorLogin,
    ...enVendorReset,
    ...enLibrary,
  },
};
interface I18nValue {
  locale: Locale;
  dir: Dir;
  t: (key: string, vars?: Record<string, string | number>) => string;
  setLocale: (locale: Locale) => void;
  toggleLocale: () => void;
}

const I18nContext = createContext<I18nValue | null>(null);

function readInitialLocale(): Locale {
  if (typeof window === 'undefined') return DEFAULT_LOCALE;
  return resolveLocale(window.location.search, window.localStorage.getItem(LOCALE_STORAGE_KEY));
}

function interpolate(template: string, vars?: Record<string, string | number>): string {
  if (!vars) return template;
  return template.replace(/\{(\w+)\}/g, (match, name: string) =>
    name in vars ? String(vars[name]) : match,
  );
}

/**
 * `initialLocale` is for a render with no browser behind it, where the effect
 * that reads the address bar never runs: a test says which language it wants.
 */
export function LocaleProvider({
  children,
  initialLocale,
}: {
  children: ReactNode;
  initialLocale?: Locale;
}) {
  const [locale, setLocaleState] = useState<Locale>(initialLocale ?? DEFAULT_LOCALE);

  // Whatever we resolved is stored, so the next page holds it even though the
  // link that got here carried no `?lang=` of its own.
  useEffect(() => {
    const resolved = readInitialLocale();
    window.localStorage.setItem(LOCALE_STORAGE_KEY, resolved);
    setLocaleState(resolved);
  }, []);

  const dir: Dir = locale === 'ar' ? 'rtl' : 'ltr';

  useEffect(() => {
    const root = document.documentElement;
    root.lang = locale;
    root.dir = dir;
  }, [locale, dir]);

  const setLocale = useCallback((next: Locale) => {
    setLocaleState(next);
    window.localStorage.setItem(LOCALE_STORAGE_KEY, next);
    // The address bar follows the choice, so a reload, a bookmark or a link
    // copied from it comes back in the language the reader picked.
    const search = localeInSearch(window.location.search, next);
    if (search !== window.location.search) {
      const { pathname, hash } = window.location;
      window.history.replaceState(window.history.state, '', `${pathname}${search}${hash}`);
    }
  }, []);

  const t = useCallback(
    (key: string, vars?: Record<string, string | number>) =>
      interpolate(dictionaries[locale][key] ?? key, vars),
    [locale],
  );

  const value = useMemo<I18nValue>(
    () => ({
      locale,
      dir,
      t,
      setLocale,
      toggleLocale: () => setLocale(locale === 'ar' ? 'en' : 'ar'),
    }),
    [locale, dir, t, setLocale],
  );

  return <I18nContext.Provider value={value}>{children}</I18nContext.Provider>;
}

export function useI18n(): I18nValue {
  const value = useContext(I18nContext);
  if (!value) throw new Error('useI18n must be used inside LocaleProvider');
  return value;
}
