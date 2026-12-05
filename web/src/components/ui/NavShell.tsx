'use client';

import { useCallback, useEffect, useId, useRef, useState, type ReactNode } from 'react';
import { isDemoBackend } from '@/lib/supabase';
import { useI18n } from '@/i18n';
import { Pill } from './Pill';
import { IconClose, IconLogOut, IconMenu, IconMore } from './icons';
import shell from './app-shell.module.css';
import { splitNav } from './nav-model';

export interface NavEntry {
  key: string;
  labelKey: string;
  icon: ReactNode;
  href?: string;
  /** False draws a disabled item with a "coming soon" pill. */
  ready?: boolean;
  /** A short label for the bottom tab; the drawer keeps `labelKey`. */
  tabLabelKey?: string;
}

/**
 * One shell for the vendor and admin dashboards (Ali 61829908). Above the
 * breakpoint it is the sidebar every screen already had; below it the
 * dashboard becomes a phone product: a sticky top bar, bottom tabs for the
 * screens the role opens most, and a drawer holding everything else plus
 * the account actions. Logical CSS properties keep it mirrored in Arabic,
 * which is the default language.
 */
export function NavShell({
  activeKey,
  onSignOut,
  fixture = false,
  items,
  primaryKeys,
  subtitleKey,
  compactAt,
  children,
}: {
  activeKey: string;
  onSignOut: () => void;
  /** This screen still shows fixture data. The Demo data pill shows only then (or in a demo build). */
  fixture?: boolean;
  items: NavEntry[];
  /** The keys that get a bottom tab, in order. Four for both roles. */
  primaryKeys: readonly string[];
  subtitleKey: string;
  /** Below this width the sidebar becomes phone chrome (mirrors a tokens.css breakpoint). */
  compactAt: 768 | 899;
  children: ReactNode;
}) {
  const { t } = useI18n();
  const [drawerOpen, setDrawerOpen] = useState(false);
  const drawerId = useId();
  const closeRef = useRef<HTMLButtonElement>(null);
  // Whatever opened the drawer gets focus back when it closes.
  const openerRef = useRef<HTMLElement | null>(null);
  // The offset the page sat at when the drawer opened, put back on close.
  const scrollRef = useRef<number | null>(null);
  const wasOpenRef = useRef(false);
  const close = useCallback(() => setDrawerOpen(false), []);

  const open = useCallback((event: { currentTarget: HTMLElement }) => {
    openerRef.current = event.currentTarget;
    setDrawerOpen(true);
  }, []);

  // The drawer is an overlay: while it is open the page behind it must not
  // scroll, or closing it leaves the vendor somewhere else on the page.
  // Overflow alone is not enough on iOS Safari, so the body is pinned at the
  // current offset instead, and the offset is put back when the drawer closes
  // without navigating. A close caused by tapping a nav link never restores
  // it, because the next page has to start at the top: that path unmounts the
  // shell, and the restore lives in the close path below, not in the cleanup.
  useEffect(() => {
    if (!drawerOpen) {
      if (!wasOpenRef.current) return;
      wasOpenRef.current = false;
      const offset = scrollRef.current;
      scrollRef.current = null;
      if (offset !== null) window.scrollTo(0, offset);
      return;
    }

    wasOpenRef.current = true;
    const html = document.documentElement;
    const body = document.body;
    const offset = window.scrollY;
    scrollRef.current = offset;
    const previous = {
      htmlOverflow: html.style.overflow,
      bodyOverflow: body.style.overflow,
      bodyPosition: body.style.position,
      bodyTop: body.style.top,
      bodyWidth: body.style.width,
    };
    html.style.overflow = 'hidden';
    body.style.overflow = 'hidden';
    body.style.position = 'fixed';
    body.style.top = `-${offset}px`;
    body.style.width = '100%';

    return () => {
      html.style.overflow = previous.htmlOverflow;
      body.style.overflow = previous.bodyOverflow;
      body.style.position = previous.bodyPosition;
      body.style.top = previous.bodyTop;
      body.style.width = previous.bodyWidth;
    };
  }, [drawerOpen]);

  // Focus moves in with the drawer and goes back to the control that opened
  // it, so a keyboard user is never dropped at the top of the document.
  useEffect(() => {
    if (drawerOpen) {
      closeRef.current?.focus();
      return;
    }
    const opener = openerRef.current;
    if (opener) {
      openerRef.current = null;
      opener.focus();
    }
  }, [drawerOpen]);

  useEffect(() => {
    if (!drawerOpen) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') close();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [drawerOpen, close]);

  const { primary, rest } = splitNav(items, primaryKeys);

  const navLink = (item: NavEntry, className: string) => {
    const isActive = item.key === activeKey;
    const content = (
      <>
        {item.icon}
        <span className={shell.navLabel}>{t(item.labelKey)}</span>
        {item.ready === false ? (
          <span className={shell.navSoon}>
            <Pill tone="neutral">{t('common.comingSoon')}</Pill>
          </span>
        ) : null}
      </>
    );
    const classes = `${className} ${isActive ? shell.navItemActive : ''}`;
    return item.href ? (
      <a
        className={classes}
        href={item.href}
        aria-current={isActive ? 'page' : undefined}
        onClick={close}
      >
        {content}
      </a>
    ) : (
      <button
        type="button"
        className={classes}
        aria-current={isActive ? 'page' : undefined}
        aria-disabled={item.ready === false ? true : undefined}
        disabled={item.ready === false}
      >
        {content}
      </button>
    );
  };

  const brand = (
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
        <span className={shell.brandSubtitle}>{t(subtitleKey)}</span>
      </div>
    </div>
  );

  const account = (
    <div className={shell.sidebarFooter}>
      {isDemoBackend || fixture ? <Pill tone="neutral">{t('common.demoData')}</Pill> : null}
      <button type="button" className={shell.signOut} onClick={onSignOut}>
        <IconLogOut size="sm" />
        <span>{t('common.signOut')}</span>
      </button>
    </div>
  );

  return (
    <div className={shell.shell} data-compact-at={compactAt}>
      <aside className={shell.sidebar}>
        {brand}
        <nav className={shell.nav} aria-label={t('nav.primary')}>
          <ul className={shell.navList}>
            {items.map((item) => (
              <li key={item.key}>{navLink(item, shell.navItem)}</li>
            ))}
          </ul>
        </nav>
        {account}
      </aside>

      <header className={shell.topbar}>
        <button
          type="button"
          className={shell.topbarButton}
          aria-label={t('nav.openMenu')}
          aria-expanded={drawerOpen}
          aria-controls={drawerId}
          onClick={open}
        >
          <IconMenu />
        </button>
        <span className={shell.topbarBrand}>{t('brand.name')}</span>
      </header>

      {drawerOpen ? (
        <button
          type="button"
          className={shell.scrim}
          aria-label={t('nav.closeMenu')}
          onClick={close}
        />
      ) : null}

      <div
        id={drawerId}
        className={shell.drawer}
        data-open={drawerOpen ? 'true' : 'false'}
        role="dialog"
        aria-modal="true"
        inert={!drawerOpen}
        aria-label={t('nav.allScreens')}
        aria-hidden={drawerOpen ? undefined : true}
      >
        <div className={shell.drawerHead}>
          {brand}
          <button
            type="button"
            ref={closeRef}
            className={shell.topbarButton}
            aria-label={t('nav.closeMenu')}
            onClick={close}
          >
            <IconClose />
          </button>
        </div>
        <nav className={shell.nav} aria-label={t('nav.allScreens')}>
          <ul className={shell.navList}>
            {rest.map((item) => (
              <li key={item.key}>{navLink(item, shell.navItem)}</li>
            ))}
          </ul>
        </nav>
        {account}
      </div>

      <div className={shell.content}>{children}</div>

      <nav className={shell.tabs} aria-label={t('nav.primary')}>
        {primary.map((item) => {
          const isActive = item.key === activeKey;
          return (
            <a
              key={item.key}
              className={`${shell.tab} ${isActive ? shell.tabActive : ''}`}
              href={item.href}
              aria-current={isActive ? 'page' : undefined}
            >
              {item.icon}
              <span className={shell.tabLabel}>{t(item.tabLabelKey ?? item.labelKey)}</span>
            </a>
          );
        })}
        <button
          type="button"
          className={shell.tab}
          aria-label={t('nav.openMenu')}
          aria-expanded={drawerOpen}
          aria-controls={drawerId}
          onClick={open}
        >
          <IconMore />
          <span className={shell.tabLabel}>{t('nav.more')}</span>
        </button>
      </nav>
    </div>
  );
}
