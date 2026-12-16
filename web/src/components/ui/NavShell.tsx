'use client';

import { useCallback, useEffect, useId, useRef, useState, type ReactNode } from 'react';
import { isDemoBackend } from '@/lib/supabase';
import { useI18n } from '@/i18n';
import { Pill } from './Pill';
import { IconClose, IconLogOut, IconMenu, IconMore } from './icons';
import shell from './app-shell.module.css';
import { navHref, navSections, splitNav } from './nav-model';
import { pinPage, type ScrollLock } from './scroll-lock';

export interface NavEntry {
  key: string;
  labelKey: string;
  /** A quiet heading this row sits under; rows without one share a section. */
  group?: string;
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
  const { t, locale } = useI18n();
  const [drawerOpen, setDrawerOpen] = useState(false);
  // The address bar's query string, read after mount so the prerendered HTML
  // and the first client render agree. Every nav link takes the language out of
  // it, which is how `?lang=` survives a tab click; the screen's own parameters
  // stay on the screen. Switching the language rewrites the address in place,
  // so the links are re-read then, and on a back or forward step.
  const [search, setSearch] = useState('');
  // The links are inert until this flips. Before the first effect flush the
  // hrefs are the prerendered bare ones, and following one lands the reader in
  // the default language and stores it, so a click in that moment is answered
  // with nothing at all rather than with the wrong language.
  const [ready, setReady] = useState(false);
  useEffect(() => {
    const sync = () => setSearch(window.location.search);
    sync();
    setReady(true);
    window.addEventListener('popstate', sync);
    return () => window.removeEventListener('popstate', sync);
  }, [locale]);
  const drawerId = useId();
  const closeRef = useRef<HTMLButtonElement>(null);
  // Whatever opened the drawer gets focus back when it closes.
  const openerRef = useRef<HTMLElement | null>(null);
  // The offset the page sat at when the drawer opened, put back on close.
  const scrollRef = useRef<ScrollLock | null>(null);
  const wasOpenRef = useRef(false);
  const close = useCallback(() => setDrawerOpen(false), []);
  // The rail scrolls when the viewport cannot hold every destination. The fade
  // at its foot is the affordance that says so, and it goes away once the last
  // row is in view.
  const railRef = useRef<HTMLElement>(null);
  const [railAtEnd, setRailAtEnd] = useState(false);
  const readRail = useCallback(() => {
    const rail = railRef.current;
    if (!rail) return;
    setRailAtEnd(rail.scrollTop + rail.clientHeight >= rail.scrollHeight - 2);
  }, []);
  useEffect(() => {
    readRail();
    window.addEventListener('resize', readRail);
    return () => window.removeEventListener('resize', readRail);
  }, [readRail, items.length]);

  const open = useCallback((event: { currentTarget: HTMLElement }) => {
    openerRef.current = event.currentTarget;
    setDrawerOpen(true);
  }, []);

  // The drawer is an overlay: while it is open the page behind it must not
  // scroll, or closing it leaves the vendor somewhere else on the page.
  // Overflow alone is not enough on iOS Safari, so the body is pinned at the
  // current offset instead (see scroll-lock.ts), and the offset is put back
  // when the drawer closes while the shell stays mounted: Escape, the scrim and
  // the close button all run through close(). A nav link runs close() too, so
  // the restore may fire just before the next document replaces this one, and
  // it does not fire at all when the shell unmounts first. Either way the vendor
  // lands at the top of the next page, which is what navigation wants.
  useEffect(() => {
    if (!drawerOpen) {
      if (!wasOpenRef.current) return undefined;
      wasOpenRef.current = false;
      const lock = scrollRef.current;
      scrollRef.current = null;
      lock?.release(true);
      return undefined;
    }

    wasOpenRef.current = true;
    const lock = pinPage(window, document);
    scrollRef.current = lock;

    return () => {
      // styles back, offset untouched: leaving this page must not drag the next
      // one to the offset the old one sat at
      lock.release(false);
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

  /** The rows with their group headings, used by the rail and the drawer alike. */
  const sections = (entries: NavEntry[]) => (
    <ul className={shell.navSections}>
      {navSections(entries).map((section) => (
        <li key={section.group || 'plain'} className={shell.navSection}>
          {section.labelKey ? (
            <h2 className={shell.navGroupTitle}>{t(section.labelKey)}</h2>
          ) : null}
          <ul className={shell.navList}>
            {section.items.map((item) => (
              <li key={item.key}>{navLink(item as NavEntry, shell.navItem)}</li>
            ))}
          </ul>
        </li>
      ))}
    </ul>
  );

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
        href={navHref(item.href, search)}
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
        <div className={shell.rail} data-scrolled-end={railAtEnd ? 'true' : 'false'}>
          <nav
            className={shell.nav}
            aria-label={t('nav.primary')}
            inert={!ready}
            ref={railRef}
            onScroll={readRail}
          >
            {sections(items)}
          </nav>
        </div>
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
        <nav className={shell.nav} aria-label={t('nav.allScreens')} inert={!ready}>
          {sections(rest)}
        </nav>
        {account}
      </div>

      <div className={shell.content}>{children}</div>

      <nav className={shell.tabs} aria-label={t('nav.primary')} inert={!ready}>
        {primary.map((item) => {
          const isActive = item.key === activeKey;
          return (
            <a
              key={item.key}
              className={`${shell.tab} ${isActive ? shell.tabActive : ''}`}
              href={item.href ? navHref(item.href, search) : undefined}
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
