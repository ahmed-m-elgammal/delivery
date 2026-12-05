'use client';

import { useEffect, useRef, useState } from 'react';
import { Avatar } from '@/components/ui/Avatar';
import { Pill } from '@/components/ui/Pill';
import { Toggle } from '@/components/ui/Toggle';
import { IconGlobe, IconMore, IconVolume, IconVolumeOff } from '@/components/ui/icons';
import { BUSY_PAUSE_CHOICE, useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
import { useInstallPrompt } from '@/features/pwa/presentation/useInstallPrompt';
import { useI18n } from '@/i18n';
import { topbarStatus } from '../../domain/topbar-status';
import type { VendorSessionState } from '../useVendorSession';
import topbar from './vendor-top-bar.module.css';

interface VendorTopBarProps {
  title: string;
  session: VendorSessionState;
  onToggleSound: () => void;
}

/**
 * The vendor's status and controls, told apart: the branch's own open/closed
 * state (opening hours, a closure) is a read-only pill with the reason under
 * it, the vendor's manual pause is its own labelled switch, and everything
 * secondary (language, install) lives behind one menu.
 */
export function VendorTopBar({ title, session, onToggleSound }: VendorTopBarProps) {
  const { t, locale, toggleLocale } = useI18n();
  const { vendor, soundEnabled } = session;
  const branch = useBranchStatus();
  const installer = useInstallPrompt();
  const [menuOpen, setMenuOpen] = useState(false);
  const menuRoot = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!menuOpen) return undefined;
    const onPointer = (event: PointerEvent) => {
      if (!menuRoot.current?.contains(event.target as Node)) setMenuOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setMenuOpen(false);
    };
    document.addEventListener('pointerdown', onPointer);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onPointer);
      document.removeEventListener('keydown', onKey);
    };
  }, [menuOpen]);

  const vendorName = vendor ? (locale === 'ar' ? vendor.nameAr : vendor.nameEn) : t('session.adminName');
  // On a phone the bar shows the branch, which is the half of the identity the
  // vendor cannot infer; the full "owner - branch" comes back from 768 up.
  const branchName = vendor
    ? (locale === 'ar' ? vendor.branchAr : vendor.branchEn) || vendorName
    : t('session.adminName');
  const initial = vendor ? (locale === 'ar' ? vendor.initialAr : vendor.initialEn) : t('session.adminInitial');
  const paused = branch.paused;
  // The pill is the branch's own state, never the manual pause: that has its
  // own switch below, so the two are not read as the same thing.
  const status = topbarStatus({
    isOpen: branch.isOpen,
    closedByClosure: branch.closedByClosure,
    paused,
  });
  const pauseHint =
    paused && branch.pausedUntilClock
      ? t('topbar.pauseUntil', { time: branch.pausedUntilClock })
      : t('header.busyHint');

  // one label and one icon for the sound control, wherever it is rendered:
  // the bar button and the compact menu row must never name it differently
  const soundLabel = soundEnabled ? t('header.soundOn') : t('header.soundOff');
  const SoundIcon = soundEnabled ? IconVolume : IconVolumeOff;

  const pick = (run: () => void) => () => {
    setMenuOpen(false);
    run();
  };

  return (
    <header className={topbar.topbar}>
      <div className={topbar.heading}>
        <h1 className={topbar.title}>{title}</h1>
        <span className={topbar.identity} title={vendorName}>
          <Avatar initial={initial} label={vendorName} />
          <span className={topbar.vendorName}>{vendorName}</span>
          <span className={topbar.branchName}>{branchName}</span>
        </span>
      </div>

      <div className={topbar.controls}>
        {/* an open branch prints nothing on a phone: the pill that says
            "normal" costs a row and teaches the vendor to ignore it */}
        <div className={`${topbar.stateGroup} ${status.quiet ? topbar.stateGroupQuiet : ''}`}>
          <Pill tone={status.statusTone}>{t(status.statusKey)}</Pill>
          <span className={topbar.hint}>{t(status.reasonKey)}</span>
        </div>

        {/* when the hours say open the branch pill is gone, so the pause has
            to say in words that orders are stopped: a crimson switch and a
            control name leave the vendor to infer it */}
        {paused && status.quiet ? (
          <span className={topbar.pauseNotice}>
            <Pill tone="warning">{t('topbar.pausedNotice')}</Pill>
          </span>
        ) : null}

        <div className={topbar.pauseGroup}>
          <span className={topbar.groupLabel}>{t('topbar.pauseTitle')}</span>
          <Toggle
            checked={paused}
            label={paused ? t('topbar.pauseOn') : t('topbar.pauseOff')}
            ariaLabel={`${t('topbar.pauseTitle')}: ${paused ? t('topbar.pauseOn') : t('topbar.pauseOff')}`}
            hint={pauseHint}
            disabled={branch.busySaving}
            onChange={() => (paused ? branch.resume() : branch.pause(BUSY_PAUSE_CHOICE))}
          />
        </div>

        <button
          type="button"
          className={`${topbar.iconButton} ${topbar.soundButton} ${soundEnabled ? topbar.iconButtonOn : ''}`}
          onClick={onToggleSound}
          title={soundEnabled ? t('header.soundHintOn') : t('header.soundHintOff')}
          aria-pressed={soundEnabled}
          aria-label={soundLabel}
        >
          <SoundIcon size="sm" />
          <span className={topbar.iconButtonText}>{soundLabel}</span>
        </button>

        <div className={topbar.menuRoot} ref={menuRoot}>
          <button
            type="button"
            className={topbar.iconButton}
            aria-haspopup="menu"
            aria-expanded={menuOpen}
            aria-label={t('topbar.more')}
            title={t('topbar.more')}
            onClick={() => setMenuOpen((value) => !value)}
          >
            <IconMore size="sm" />
          </button>
          {menuOpen ? (
            <div className={topbar.scrim} aria-hidden="true" onClick={() => setMenuOpen(false)} />
          ) : null}
          {menuOpen ? (
            <ul className={topbar.menu} role="menu">
              <li role="none" className={topbar.menuSoundItem}>
                <button
                  type="button"
                  role="menuitem"
                  className={topbar.menuItem}
                  onClick={pick(onToggleSound)}
                >
                  <SoundIcon size="sm" />
                  <span>{soundLabel}</span>
                </button>
              </li>
              <li role="none">
                <button
                  type="button"
                  role="menuitem"
                  className={topbar.menuItem}
                  onClick={pick(toggleLocale)}
                >
                  <IconGlobe size="sm" />
                  <span>{t('common.switchLanguage')}</span>
                </button>
              </li>
              {installer.canInstall ? (
                <li role="none">
                  <button
                    type="button"
                    role="menuitem"
                    className={topbar.menuItem}
                    title={t('pwa.installHint')}
                    onClick={pick(() => void installer.install())}
                  >
                    <span>{t('pwa.install')}</span>
                  </button>
                </li>
              ) : null}
            </ul>
          ) : null}
        </div>
      </div>
    </header>
  );
}
