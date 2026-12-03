'use client';

import { Avatar } from '@/components/ui/Avatar';
import { Pill } from '@/components/ui/Pill';
import { Toggle } from '@/components/ui/Toggle';
import { IconGlobe, IconVolume, IconVolumeOff } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import type { VendorSessionState } from '../useVendorSession';
import topbar from './vendor-top-bar.module.css';

interface VendorTopBarProps {
  title: string;
  session: VendorSessionState;
  onToggleSound: () => void;
}

export function VendorTopBar({ title, session, onToggleSound }: VendorTopBarProps) {
  const { t, locale, toggleLocale } = useI18n();
  const { vendor, busy, soundEnabled, toggleBusy } = session;
  const vendorName = locale === 'ar' ? vendor.nameAr : vendor.nameEn;
  const statusKey = vendor.isOpen ? 'header.vendorStatusOpen' : 'header.vendorStatusClosed';

  return (
    <header className={topbar.topbar}>
      <h1 className={topbar.title}>{title}</h1>

      <div className={topbar.controls}>
        <span className={topbar.vendorName}>{vendorName}</span>

        <Pill tone={vendor.isOpen ? 'success' : 'neutral'}>{t(statusKey)}</Pill>
        {busy ? <Pill tone="warning">{t('header.paused')}</Pill> : null}

        <Toggle
          checked={busy}
          label={t('header.busy')}
          hint={t('header.busyHint')}
          onChange={toggleBusy}
        />

        <button
          type="button"
          className={`${topbar.iconButton} ${soundEnabled ? topbar.iconButtonOn : ''}`}
          onClick={onToggleSound}
          title={soundEnabled ? t('header.soundHintOn') : t('header.soundHintOff')}
          aria-pressed={soundEnabled}
        >
          {soundEnabled ? <IconVolume size="sm" /> : <IconVolumeOff size="sm" />}
          <span>{soundEnabled ? t('header.soundOn') : t('header.soundOff')}</span>
        </button>

        <button
          type="button"
          className={topbar.iconButton}
          onClick={toggleLocale}
          aria-label={t('common.switchLanguageLabel')}
        >
          <IconGlobe size="sm" />
          <span>{t('common.switchLanguage')}</span>
        </button>

        <Avatar initial={locale === 'ar' ? vendor.initialAr : vendor.initialEn} label={vendorName} />
      </div>
    </header>
  );
}
