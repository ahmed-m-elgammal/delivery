'use client';

import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { formatHour, PAUSE_CHOICES } from '@/features/branch/domain/branch-status';
import { useI18n } from '@/i18n';
import { statusFor } from '../../domain/hours-status';
import { useBranchStatus } from '../BranchStatusProvider';
import { HoursClosuresCard } from './HoursClosuresCard';
import { HoursWeekCard } from './HoursWeekCard';
import styles from './hours.module.css';

/**
 * Hours and busy: when the branch trades, the closures that stop it for a day
 * or two, and the pause that stops new orders without touching the ones on the
 * board.
 *
 * The open/closed line is read from the saved week and closures, the same rule
 * place_order enforces, so this screen cannot show a branch as open while the
 * ordering guard refuses it. Closing for now is a closure from now until the
 * branch would have shut, which ends by itself.
 */
export function HoursView() {
  const { t, locale } = useI18n();
  const branch = useBranchStatus();
  const paused = branch.paused;
  // A closed branch is closed, whatever pause was running when it closed.
  const status = statusFor({
    isOpen: branch.isOpen,
    closedByClosure: branch.closedByClosure,
    paused: branch.isOpen && paused,
  });
  const showPaused = branch.isOpen && paused;

  return (
    <div className={styles.page}>
      {/* the screen title lives in the top bar, like the orders board */}
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('hours.subtitle')}</p>
      </header>

      {branch.error ? (
        <p className={styles.error} role="alert">
          {t(`hours.error.${branch.error}`)}
        </p>
      ) : null}

      {branch.busyError ? (
        <p className={styles.error} role="alert">
          {t('hours.busyError')}
        </p>
      ) : null}

      <section className={styles.card} aria-labelledby="hours-status">
        <div className={styles.statusRow}>
          <div className={styles.statusText}>
            <h2 className={styles.cardTitle} id="hours-status">
              {t('hours.statusTitle')}
            </h2>
            <span className={styles.statusLabel}>
              {status.textKey === 'hours.pausedUntil'
                ? t('hours.pausedUntil', {
                    time: formatHour(branch.pausedUntilClock ?? '00:00', locale),
                  })
                : t(status.textKey)}
            </span>
          </div>
          <Pill tone={status.tone}>{t(status.pillKey)}</Pill>
        </div>

        <div className={styles.statusActions}>
          {status.action === 'close' ? (
            <Button variant="secondary" onClick={() => void branch.closeNow()}>
              {t('hours.closeForToday')}
            </Button>
          ) : status.action === 'reopen' ? (
            <Button variant="secondary" onClick={() => void branch.reopenNow()}>
              {t('hours.reopenNow')}
            </Button>
          ) : null}
          <p className={styles.cardHint}>{t(status.hintKey)}</p>
        </div>
      </section>

      <section className={styles.card} aria-labelledby="hours-pause">
        <div className={styles.statusText}>
          <h2 className={styles.cardTitle} id="hours-pause">
            {t('hours.pauseTitle')}
          </h2>
          <p className={styles.cardHint}>{t('hours.pauseHint')}</p>
        </div>

        {showPaused ? (
          <div className={styles.pauseNotice}>
            <span>
              {t('hours.pausedUntil', {
                time: formatHour(branch.pausedUntilClock ?? '00:00', locale),
              })}
            </span>
            <Button variant="secondary" disabled={branch.busySaving} onClick={branch.resume}>
              {t('hours.resume')}
            </Button>
          </div>
        ) : (
          <div className={styles.chips}>
            {PAUSE_CHOICES.map((choice) => (
              <button
                key={choice.key}
                type="button"
                className={styles.chip}
                disabled={branch.busySaving}
                onClick={() => branch.pause(choice)}
              >
                {t(choice.labelKey)}
              </button>
            ))}
          </div>
        )}
      </section>

      <HoursWeekCard />
      <HoursClosuresCard />

      {branch.dirty ? (
        <div className={styles.saveBar} role="status">
          <span className={styles.dirtyNote}>
            {branch.saving ? t('hours.saving') : t('hours.unsaved')}
          </span>
          <Button onClick={() => void branch.save()} disabled={branch.saving}>
            {t('hours.save')}
          </Button>
        </div>
      ) : null}
    </div>
  );
}
