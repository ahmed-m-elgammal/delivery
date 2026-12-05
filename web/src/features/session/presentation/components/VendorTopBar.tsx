'use client';

import { useEffect, useRef, useState } from 'react';
import { Avatar } from '@/components/ui/Avatar';
import { Pill } from '@/components/ui/Pill';
import { IconGlobe, IconMore, IconVolume, IconVolumeOff } from '@/components/ui/icons';
import { PAUSE_CHOICES } from '@/features/branch/domain/branch-status';
import { useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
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
  const [pauseOpen, setPauseOpen] = useState(false);
  const menuRoot = useRef<HTMLDivElement>(null);
  const pauseRoot = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!menuOpen && !pauseOpen) return undefined;
    const onPointer = (event: PointerEvent) => {
      const target = event.target as Node;
      if (!menuRoot.current?.contains(target)) setMenuOpen(false);
      if (!pauseRoot.current?.contains(target)) setPauseOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== 'Escape') return;
      setMenuOpen(false);
      setPauseOpen(false);
    };
    document.addEventListener('pointerdown', onPointer);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onPointer);
      document.removeEventListener('keydown', onKey);
    };
  }, [menuOpen, pauseOpen]);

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

  // one label and one icon for the sound control, wherever it is rendered:
  // the bar button and the compact menu row must never name it differently
  const pauseLabel = branch.pausedUntilClock
    ? t('topbar.pauseUntil', { time: branch.pausedUntilClock })
    : t('topbar.pausedNotice');
  const soundLabel = soundEnabled ? t('header.soundOn') : t('header.soundOff');
  const SoundIcon = soundEnabled ? IconVolume : IconVolumeOff;

  const pick = (run: () => void) => () => {
    setMenuOpen(false);
    run();
  };

  const pickPause = (run: () => void) => () => {
    setPauseOpen(false);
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

        {/* The pause is reported here and set from here: the chip carries the
            state, and tapping it offers the same three durations the hours
            card offers, so a vendor at rush hour stops orders from the screen
            they are standing on. It never picks a length on their behalf. */}
        <div className={topbar.menuRoot} ref={pauseRoot}>
          <button
            type="button"
            className={topbar.pauseButton}
            aria-haspopup="menu"
            aria-expanded={pauseOpen}
            aria-label={paused ? pauseLabel : t('topbar.pauseAction')}
            onClick={() => setPauseOpen((value) => !value)}
          >
            <Pill tone={paused ? 'warning' : 'neutral'}>
              {paused ? pauseLabel : t('topbar.pauseAction')}
            </Pill>
          </button>
          {pauseOpen ? (
            <div className={topbar.scrim} aria-hidden="true" onClick={() => setPauseOpen(false)} />
          ) : null}
          {pauseOpen ? (
            <ul className={topbar.menu} role="menu">
              {paused ? (
                <li role="none">
                  <button
                    type="button"
                    role="menuitem"
                    className={topbar.menuItem}
                    disabled={branch.busySaving}
                    onClick={pickPause(branch.resume)}
                  >
                    {t('hours.resume')}
                  </button>
                </li>
              ) : (
                PAUSE_CHOICES.map((choice) => (
                  <li key={choice.key} role="none">
                    <button
                      type="button"
                      role="menuitem"
                      className={topbar.menuItem}
                      disabled={branch.busySaving}
                      onClick={pickPause(() => branch.pause(choice))}
                    >
                      {t(choice.labelKey)}
                    </button>
                  </li>
                ))
              )}
            </ul>
          ) : null}
        </div>

        {/* On a phone the sound control lives in the sheet, so a muted speaker
            here is the only thing on the bar that says the phone is not
            listening. It shows only when sound is off: on, it costs nothing. */}
        {!soundEnabled ? (
          <span className={topbar.soundOffChip} role="img" aria-label={soundLabel} title={soundLabel}>
            <IconVolumeOff size="sm" />
          </span>
        ) : null}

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
