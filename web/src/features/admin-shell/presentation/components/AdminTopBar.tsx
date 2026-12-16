'use client';

import type { ReactNode } from 'react';
import { Avatar } from '@/components/ui/Avatar';
import { adminAvatarProps } from '../../domain/admin-identity';
import { IconChevronDown, IconGlobe, IconLogOut } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import type { AdminSessionState } from '../useAdminSession';
import topbar from './admin-top-bar.module.css';

/**
 * The one header every admin screen wears: what this screen is, the action it
 * owns, and who is signed in. It stays at the top while the page scrolls, so
 * the screen's action is never out of reach.
 */
export function AdminTopBar({
  title,
  subtitle,
  actions,
  session,
}: {
  title: string;
  /** One line under the title, only where the screen needs a sentence to open. */
  subtitle?: string;
  /** The screen's own control, kept beside the title instead of floating. */
  actions?: ReactNode;
  session: AdminSessionState;
}) {
  const { t, locale, toggleLocale } = useI18n();
  const name = locale === 'ar' ? session.admin.nameAr : session.admin.nameEn;
  return (
    <header className={topbar.topbar}>
      <div className={topbar.titleWrap}>
        <h1 className={topbar.title}>{title}</h1>
        {subtitle ? <p className={topbar.subtitle}>{subtitle}</p> : null}
      </div>
      <div className={topbar.controls}>
        {actions ? <div className={topbar.actions}>{actions}</div> : null}
        <button
          type="button"
          className={topbar.iconButton}
          onClick={toggleLocale}
          aria-label={t('common.switchLanguageLabel')}
          title={t('common.switchLanguageLabel')}
        >
          <IconGlobe size="sm" />
          <span>{t('common.switchLanguage')}</span>
        </button>
        <details className={topbar.account}>
          <summary className={topbar.accountSummary}>
            <Avatar {...adminAvatarProps(session.admin, locale)} />
            <span className={topbar.accountName}>{name}</span>
            <IconChevronDown size="sm" />
          </summary>
          <div className={topbar.accountMenu}>
            <button type="button" className={topbar.accountItem} onClick={session.signOut}>
              <IconLogOut size="sm" />
              <span>{t('common.signOut')}</span>
            </button>
          </div>
        </details>
      </div>
    </header>
  );
}
