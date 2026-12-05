/**
 * The dashboard navigation as plain data, so the two shells stay thin and the
 * phone-chrome rules can be tested without rendering React. Icons live with
 * the shells; the copy lives in the i18n dictionaries under `labelKey`.
 */
export interface NavSpec {
  key: string;
  labelKey: string;
  href?: string;
  /** False draws the item disabled with a "coming soon" pill. */
  ready?: boolean;
  /** A short label for the bottom tab; the drawer keeps `labelKey`. */
  tabLabelKey?: string;
}

/** Vendor destinations, in sidebar order. */
export const VENDOR_NAV: NavSpec[] = [
  { key: 'orders', labelKey: 'nav.liveOrders', href: '/', ready: true },
  { key: 'menu', labelKey: 'nav.menu', href: '/menu/', ready: true },
  { key: 'hours', labelKey: 'nav.hoursBusy', href: '/hours/', ready: true, tabLabelKey: 'nav.tab.hours' },
  { key: 'promos', labelKey: 'nav.promos', href: '/promos/', ready: true },
  { key: 'history', labelKey: 'nav.history', href: '/history/', ready: true },
  { key: 'branch', labelKey: 'nav.branch', href: '/branch/', ready: true },
  { key: 'insights', labelKey: 'nav.insights', href: '/insights/', ready: true },
  { key: 'payouts', labelKey: 'nav.payouts', href: '/payouts/', ready: true },
];

/** The four a vendor opens on a phone get the bottom tabs; the rest live in the drawer. */
export const VENDOR_PRIMARY_KEYS = ['orders', 'menu', 'hours', 'payouts'] as const;

/** Admin destinations, in sidebar order. */
export const ADMIN_NAV: NavSpec[] = [
  { key: 'overview', labelKey: 'admin.nav.overview', href: '/admin/' },
  { key: 'board', labelKey: 'admin.nav.board', href: '/admin/board/' },
  { key: 'vendors', labelKey: 'admin.nav.vendors', href: '/admin/vendors/' },
  { key: 'orders', labelKey: 'admin.nav.orders', href: '/admin/orders/' },
  { key: 'customers', labelKey: 'admin.nav.customers', href: '/admin/customers/' },
  { key: 'riders', labelKey: 'admin.nav.riders', href: '/admin/riders/' },
  { key: 'settlements', labelKey: 'admin.nav.settlements', href: '/admin/settlements/' },
  { key: 'approvals', labelKey: 'admin.nav.approvals', href: '/admin/approvals/' },
  { key: 'offers', labelKey: 'admin.nav.offers', href: '/admin/offers/' },
  { key: 'promos', labelKey: 'admin.nav.promos', href: '/admin/promos/' },
  { key: 'analytics', labelKey: 'admin.nav.analytics', href: '/admin/analytics/' },
  { key: 'ops', labelKey: 'admin.nav.ops', href: '/admin/ops/' },
  { key: 'dispatch', labelKey: 'admin.nav.dispatch', href: '/admin/dispatch/' },
  { key: 'stuck', labelKey: 'admin.nav.stuck', href: '/admin/stuck/' },
  { key: 'growth', labelKey: 'admin.nav.growth', href: '/admin/growth/' },
  { key: 'audit', labelKey: 'admin.nav.audit', href: '/admin/audit/' },
  { key: 'settings', labelKey: 'admin.nav.settings', href: '/admin/settings/' },
];

/** The four an admin checks on a phone; the other thirteen live in the drawer. */
export const ADMIN_PRIMARY_KEYS = ['overview', 'board', 'orders', 'vendors'] as const;

/**
 * Below these widths the sidebar becomes phone chrome. They mirror
 * --shell-stack-breakpoint and --admin-compact-breakpoint in tokens.css, and
 * the media queries in app-shell.module.css.
 */
export const VENDOR_COMPACT_AT = 899;
export const ADMIN_COMPACT_AT = 768;

/**
 * Split a menu into the bottom tabs and the drawer. The tabs keep the order
 * the primary keys are written in (most opened first); the drawer keeps the
 * sidebar order so a screen never moves around between the two.
 */
export function splitNav<T extends { key: string }>(
  items: readonly T[],
  primaryKeys: readonly string[],
): { primary: T[]; rest: T[] } {
  const primary = primaryKeys
    .map((key) => items.find((item) => item.key === key))
    .filter((item): item is T => Boolean(item));
  const rest = items.filter((item) => !primaryKeys.includes(item.key));
  return { primary, rest };
}
