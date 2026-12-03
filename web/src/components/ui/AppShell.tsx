'use client';

import { useEffect, useRef, type ReactNode } from 'react';
import { useI18n } from '@/i18n';
import { Pill } from './Pill';
import {
  IconClock,
  IconLogOut,
  IconPercent,
  IconPin,
  IconReceipt,
  IconStore,
  IconWallet,
} from './icons';
import shell from './app-shell.module.css';

interface NavItem {
  key: string;
  labelKey: string;
  icon: ReactNode;
  ready: boolean;
  href?: string;
}

const NAV_ITEMS: NavItem[] = [
  { key: 'orders', labelKey: 'nav.liveOrders', icon: <IconReceipt />, ready: true, href: '/' },
  { key: 'menu', labelKey: 'nav.menu', icon: <IconStore />, ready: true, href: '/menu/' },
  { key: 'hours', labelKey: 'nav.hoursBusy', icon: <IconClock />, ready: true, href: '/hours/' },
  { key: 'promos', labelKey: 'nav.promos', icon: <IconPercent />, ready: true, href: '/promos/' },
  { key: 'branch', labelKey: 'nav.branch', icon: <IconPin />, ready: false },
  { key: 'payouts', labelKey: 'nav.payouts', icon: <IconWallet />, ready: false },
];

export function AppShell({
  activeKey,
  onSignOut,
  children,
}: {
  activeKey: string;
  onSignOut: () => void;
  children: ReactNode;
}) {
  const { t } = useI18n();
  const activeItem = useRef<HTMLAnchorElement | null>(null);

  // On a phone the menu is one scrolling row; bring the current screen into
  // view instead of leaving it half cut off at the edge.
  useEffect(() => {
    activeItem.current?.scrollIntoView({ block: 'nearest', inline: 'center' });
  }, []);

  return (
    <div className={shell.shell}>
      <aside className={shell.sidebar}>
        <div className={shell.brand}>
          <img
            className={shell.brandMark}
            src="/brand/marketak_icon.svg"
            alt=""
            width={44}
            height={44}
          />
          <div className={shell.brandText}>
            <span className={shell.brandName}>{t('brand.name')}</span>
            <span className={shell.brandSubtitle}>{t('brand.vendorArea')}</span>
          </div>
        </div>

        <nav className={shell.nav} aria-label={t('nav.primary')}>
          <ul className={shell.navList}>
            {NAV_ITEMS.map((item) => {
              const active = item.key === activeKey;
              const className = `${shell.navItem} ${active ? shell.navItemActive : ''}`;
              const content = (
                <>
                  {item.icon}
                  <span className={shell.navLabel}>{t(item.labelKey)}</span>
                  {item.ready ? null : (
                    <span className={shell.navSoon}>
                      <Pill tone="neutral">{t('common.comingSoon')}</Pill>
                    </span>
                  )}
                </>
              );
              return (
                <li key={item.key}>
                  {item.href ? (
                    <a
                      className={className}
                      href={item.href}
                      aria-current={active ? 'page' : undefined}
                      ref={active ? activeItem : undefined}
                    >
                      {content}
                    </a>
                  ) : (
                    <button
                      type="button"
                      className={className}
                      aria-current={active ? 'page' : undefined}
                      aria-disabled={item.ready ? undefined : true}
                      disabled={!item.ready}
                    >
                      {content}
                    </button>
                  )}
                </li>
              );
            })}
          </ul>
        </nav>

        <div className={shell.sidebarFooter}>
          <Pill tone="neutral">{t('common.demoData')}</Pill>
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
