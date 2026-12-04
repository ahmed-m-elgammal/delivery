'use client';

import type { ReactNode } from 'react';
import { isDemoBackend } from '@/lib/supabase';
import { useI18n } from '@/i18n';
import { Pill } from './Pill';
import { IconBell, IconCheck, IconClock, IconFlag, IconGauge, IconGlobe, IconHistory, IconLogOut, IconPercent, IconPin, IconReceipt, IconSliders, IconStore, IconTruck, IconUser, IconWallet } from './icons';
import shell from './app-shell.module.css';

interface AdminNavItem {
  key: string;
  labelKey: string;
  icon: ReactNode;
  href: string;
}

const NAV_ITEMS: AdminNavItem[] = [
  { key: 'overview', labelKey: 'admin.nav.overview', icon: <IconWallet />, href: '/admin/' },
  { key: 'board', labelKey: 'admin.nav.board', icon: <IconBell />, href: '/admin/board/' },
  { key: 'vendors', labelKey: 'admin.nav.vendors', icon: <IconStore />, href: '/admin/vendors/' },
  { key: 'orders', labelKey: 'admin.nav.orders', icon: <IconReceipt />, href: '/admin/orders/' },
  { key: 'customers', labelKey: 'admin.nav.customers', icon: <IconUser />, href: '/admin/customers/' },
  { key: 'riders', labelKey: 'admin.nav.riders', icon: <IconUser />, href: '/admin/riders/' },
  { key: 'settlements', labelKey: 'admin.nav.settlements', icon: <IconWallet />, href: '/admin/settlements/' },
  { key: 'approvals', labelKey: 'admin.nav.approvals', icon: <IconCheck />, href: '/admin/approvals/' },
  { key: 'offers', labelKey: 'admin.nav.offers', icon: <IconPercent />, href: '/admin/offers/' },
  { key: 'promos', labelKey: 'admin.nav.promos', icon: <IconGauge />, href: '/admin/promos/' },
  { key: 'analytics', labelKey: 'admin.nav.analytics', icon: <IconFlag />, href: '/admin/analytics/' },
  { key: 'ops', labelKey: 'admin.nav.ops', icon: <IconClock />, href: '/admin/ops/' },
  { key: 'dispatch', labelKey: 'admin.nav.dispatch', icon: <IconTruck />, href: '/admin/dispatch/' },
  { key: 'stuck', labelKey: 'admin.nav.stuck', icon: <IconPin />, href: '/admin/stuck/' },
  { key: 'growth', labelKey: 'admin.nav.growth', icon: <IconGlobe />, href: '/admin/growth/' },
  { key: 'audit', labelKey: 'admin.nav.audit', icon: <IconHistory />, href: '/admin/audit/' },
  { key: 'settings', labelKey: 'admin.nav.settings', icon: <IconSliders />, href: '/admin/settings/' },
];

/** Sidebar frame for every admin screen. Same look as the vendor shell, its own menu. */
export function AdminShell({
  activeKey,
  onSignOut,
  fixture = false,
  children,
}: {
  activeKey: string;
  onSignOut: () => void;
  /** This screen still shows fixture data. The Demo data pill shows only then (or in a demo build). */
  fixture?: boolean;
  children: ReactNode;
}) {
  const { t } = useI18n();
  return (
    <div className={shell.shell}>
      <aside className={shell.sidebar}>
        <div className={shell.brand}>
          <img className={shell.brandMark} src="/brand/marketak_icon.svg" alt="" width={44} height={44} />
          <div className={shell.brandText}>
            <span className={shell.brandName}>{t('brand.name')}</span>
            <span className={shell.brandSubtitle}>{t('admin.brandArea')}</span>
          </div>
        </div>

        <nav className={shell.nav} aria-label={t('nav.primary')}>
          <ul className={shell.navList}>
            {NAV_ITEMS.map((item) => {
              const active = item.key === activeKey;
              return (
                <li key={item.key}>
                  <a
                    className={`${shell.navItem} ${active ? shell.navItemActive : ''}`}
                    href={item.href}
                    aria-current={active ? 'page' : undefined}
                  >
                    {item.icon}
                    <span className={shell.navLabel}>{t(item.labelKey)}</span>
                  </a>
                </li>
              );
            })}
          </ul>
        </nav>

        <div className={shell.sidebarFooter}>
          {isDemoBackend || fixture ? <Pill tone="neutral">{t('common.demoData')}</Pill> : null}
          <button type="button" className={shell.signOut} onClick={onSignOut}>
            <IconLogOut size="sm" />
            <span>{t('common.signOut')}</span>
          </button>
        </div>
      </aside>
      <div className={shell.content}>{children}</div>
    </div>
  );
}
