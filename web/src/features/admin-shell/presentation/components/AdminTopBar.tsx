'use client';

import { Avatar } from '@/components/ui/Avatar';
import { IconGlobe } from '@/components/ui/icons';
import topbar from '@/features/session/presentation/components/vendor-top-bar.module.css';
import { useI18n } from '@/i18n';
import type { AdminSessionState } from '../useAdminSession';

export function AdminTopBar({ title, session }: { title: string; session: AdminSessionState }) {
  const { t, locale, toggleLocale } = useI18n();
  const name = locale === 'ar' ? session.admin.nameAr : session.admin.nameEn;
  return (
    <header className={topbar.topbar}>
      <h1 className={topbar.title}>{title}</h1>
      <div className={topbar.controls}>
        <span className={topbar.vendorName}>{name}</span>
        <button
          type="button"
          className={topbar.iconButton}
          onClick={toggleLocale}
          aria-label={t('common.switchLanguageLabel')}
        >
          <IconGlobe size="sm" />
          <span>{t('common.switchLanguage')}</span>
        </button>
        <Avatar initial={locale === 'ar' ? session.admin.initialAr : session.admin.initialEn} label={name} />
      </div>
    </header>
  );
}
