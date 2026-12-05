'use client';

import { Avatar } from '@/components/ui/Avatar';
import { adminAvatarProps } from '../../domain/admin-identity';
import { IconGlobe } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import type { AdminSessionState } from '../useAdminSession';
import topbar from './admin-top-bar.module.css';

export function AdminTopBar({ title, session }: { title: string; session: AdminSessionState }) {
  const { t, locale, toggleLocale } = useI18n();
  const name = locale === 'ar' ? session.admin.nameAr : session.admin.nameEn;
  return (
    <header className={topbar.topbar}>
      <h1 className={topbar.title}>{title}</h1>
      <div className={topbar.controls}>
        <span className={topbar.adminName}>{name}</span>
        <button
          type="button"
          className={topbar.iconButton}
          onClick={toggleLocale}
          aria-label={t('common.switchLanguageLabel')}
        >
          <IconGlobe size="sm" />
          <span>{t('common.switchLanguage')}</span>
        </button>
        <Avatar {...adminAvatarProps(session.admin, locale)} />
      </div>
    </header>
  );
}
