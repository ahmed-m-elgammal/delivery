/**
 * The dashboard navigation as plain data, so the two shells stay thin and the
 * phone-chrome rules can be tested without rendering React. Icons live with
 * the shells; the copy lives in the i18n dictionaries under `labelKey`.
 */
export interface NavSpec {
  key: string;
  labelKey: string;
  /**
   * Which quiet heading this row sits under. Rows without one share an unnamed
   * section, which is what the vendor menu keeps. The heading's copy is
   * `admin.navGroup.<group>`.
   */
  group?: string;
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
  { key: 'offers', labelKey: 'nav.offers', href: '/offers/', ready: true },
  { key: 'history', labelKey: 'nav.history', href: '/history/', ready: true },
  { key: 'branch', labelKey: 'nav.branch', href: '/branch/', ready: true },
  { key: 'branding', labelKey: 'nav.branding', href: '/branding/', ready: true },
  { key: 'insights', labelKey: 'nav.insights', href: '/insights/', ready: true },
  { key: 'payouts', labelKey: 'nav.payouts', href: '/payouts/', ready: true },
];

/** The four a vendor opens on a phone get the bottom tabs; the rest live in the drawer. */
export const VENDOR_PRIMARY_KEYS = ['orders', 'menu', 'hours', 'payouts'] as const;

/** The five admin groups, in the order they appear, with the copy that names them. */
export const ADMIN_NAV_GROUPS = ['today', 'orders', 'money', 'ops', 'admin'] as const;

/** Admin destinations, in sidebar order, each under one of the five groups. */
export const ADMIN_NAV: NavSpec[] = [
  { key: 'overview', labelKey: 'admin.nav.overview', href: '/admin/', group: 'today' },
  { key: 'board', labelKey: 'admin.nav.board', href: '/admin/board/', group: 'today' },
  { key: 'vendors', labelKey: 'admin.nav.vendors', href: '/admin/vendors/', group: 'orders' },
  { key: 'orders', labelKey: 'admin.nav.orders', href: '/admin/orders/', group: 'orders' },
  { key: 'customers', labelKey: 'admin.nav.customers', href: '/admin/customers/', group: 'orders' },
  { key: 'riders', labelKey: 'admin.nav.riders', href: '/admin/riders/', group: 'orders' },
  { key: 'refusals', labelKey: 'admin.nav.refusals', href: '/admin/refusals/', group: 'orders' },
  { key: 'settlements', labelKey: 'admin.nav.settlements', href: '/admin/settlements/', group: 'money' },
  { key: 'approvals', labelKey: 'admin.nav.approvals', href: '/admin/approvals/', group: 'money' },
  { key: 'offers', labelKey: 'admin.nav.offers', href: '/admin/offers/', group: 'money' },
  { key: 'promos', labelKey: 'admin.nav.promos', href: '/admin/promos/', group: 'money' },
  { key: 'analytics', labelKey: 'admin.nav.analytics', href: '/admin/analytics/', group: 'ops' },
  { key: 'ops', labelKey: 'admin.nav.ops', href: '/admin/ops/', group: 'ops' },
  { key: 'dispatch', labelKey: 'admin.nav.dispatch', href: '/admin/dispatch/', group: 'ops' },
  { key: 'stuck', labelKey: 'admin.nav.stuck', href: '/admin/stuck/', group: 'ops' },
  { key: 'growth', labelKey: 'admin.nav.growth', href: '/admin/growth/', group: 'ops' },
  { key: 'admins', labelKey: 'admin.nav.admins', href: '/admin/admins/', group: 'admin' },
  { key: 'audit', labelKey: 'admin.nav.audit', href: '/admin/audit/', group: 'admin' },
  { key: 'notifications', labelKey: 'admin.nav.notifications', href: '/admin/notifications/', group: 'admin' },
  { key: 'settings', labelKey: 'admin.nav.settings', href: '/admin/settings/', group: 'admin' },
];

/** The four an admin checks on a phone; the other fourteen live in the drawer. */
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

export interface NavSection {
  /** The group key, or '' for rows that sit under no heading. */
  group: string;
  /** The copy key for the heading, or '' when the section has no heading. */
  labelKey: string;
  items: NavSpec[];
}

/**
 * The rows as the shell draws them: one section per group, in the order the
 * groups are declared, and an unnamed section for rows with no group.
 */
export function navSections(items: ReadonlyArray<NavSpec>): NavSection[] {
  const sections: NavSection[] = [];
  for (const item of items) {
    const group = item.group ?? '';
    const last = sections[sections.length - 1];
    if (last && last.group === group) last.items.push(item);
    else
      sections.push({
        group,
        labelKey: group === '' ? '' : `admin.navGroup.${group}`,
        items: [item],
      });
  }
  return sections;
}

/**
 * A destination carrying the page's language, and nothing else. The language
 * rides in `?lang=`, so a bare href would drop an English reader into Arabic.
 * A screen's other parameters belong to the screen the reader is on, not to
 * every destination in the menu, so they stay behind.
 */
export function navHref(href: string, search: string): string {
  const lang = new URLSearchParams(search).get('lang');
  if (!lang) return href;
  return `${href}${href.includes('?') ? '&' : '?'}lang=${encodeURIComponent(lang)}`;
}
