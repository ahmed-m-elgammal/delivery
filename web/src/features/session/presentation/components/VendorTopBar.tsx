'use client';

import { Avatar } from '@/components/ui/Avatar';
import { Pill } from '@/components/ui/Pill';
import { Toggle } from '@/components/ui/Toggle';
import { IconGlobe, IconVolume, IconVolumeOff } from '@/components/ui/icons';
import { BUSY_PAUSE_CHOICE, useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
import { useInstallPrompt } from '@/features/pwa/presentation/useInstallPrompt';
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
  const { vendor, soundEnabled } = session;
  const branch = useBranchStatus();
  const installer = useInstallPrompt();
  const vendorName = vendor ? (locale === 'ar' ? vendor.nameAr : vendor.nameEn) : t('session.adminName');
  const initial = vendor ? (locale === 'ar' ? vendor.initialAr : vendor.initialEn) : t('session.adminInitial');
  const paused = branch.paused;
  // A closed branch is closed, whatever pause was running when it closed.
  const statusKey = !branch.isOpen
    ? 'header.vendorStatusClosed'
    : paused
      ? 'header.paused'
      : 'header.vendorStatusOpen';
  const statusTone = !branch.isOpen ? 'neutral' : paused ? 'warning' : 'success';

  return (
    <header className={topbar.topbar}>
      <h1 className={topbar.title}>{title}</h1>

      <div className={topbar.controls}>
        <span className={topbar.vendorName}>{vendorName}</span>

        <Pill tone={statusTone}>{t(statusKey)}</Pill>

        <Toggle
          checked={paused}
          label={t('header.busy')}
          hint={t('header.busyHint')}
          disabled={branch.busySaving}
          onChange={() => (paused ? branch.resume() : branch.pause(BUSY_PAUSE_CHOICE))}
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

        {installer.canInstall ? (
          <button
            type="button"
            className={topbar.iconButton}
            onClick={() => void installer.install()}
            title={t('pwa.installHint')}
          >
            <span>{t('pwa.install')}</span>
          </button>
        ) : null}

        <Avatar initial={initial} label={vendorName} />
      </div>
    </header>
  );
}
