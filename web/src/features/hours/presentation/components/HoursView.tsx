'use client';

import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { Toggle } from '@/components/ui/Toggle';
import { useBranchStatus } from '@/features/branch/presentation/BranchStatusProvider';
import { PAUSE_CHOICES, formatHour, timeOptions } from '@/features/branch/domain/branch-status';
import { useI18n } from '@/i18n';
import styles from './hours.module.css';

const TIME_OPTIONS = timeOptions();

export function HoursView() {
  const { t, locale } = useI18n();
  const branch = useBranchStatus();
  const paused = branch.pausedUntil !== null;
  // A closed branch is closed, whatever pause was running when it closed.
  const showPaused = branch.isOpen && paused;

  const statusText = !branch.isOpen
    ? t('hours.closedNow')
    : paused
      ? t('hours.pausedUntil', {
          time: formatHour(branch.pausedUntilClock ?? '00:00', locale),
        })
      : t('hours.openNow');
  const statusTone = !branch.isOpen ? 'neutral' : paused ? 'warning' : 'success';
  const statusPill = !branch.isOpen
    ? t('header.vendorStatusClosed')
    : paused
      ? t('header.paused')
      : t('header.vendorStatusOpen');

  return (
    <div className={styles.page}>
      {/* the screen title lives in the top bar, like the orders board */}
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('hours.subtitle')}</p>
      </header>

      <section className={styles.card} aria-labelledby="hours-status">
        <div className={styles.statusRow}>
          <div className={styles.statusText}>
            <h2 className={styles.cardTitle} id="hours-status">
              {t('hours.statusTitle')}
            </h2>
            <span className={styles.statusLabel}>{statusText}</span>
          </div>
          <Pill tone={statusTone}>{statusPill}</Pill>
        </div>
        <Toggle
          checked={branch.isOpen}
          label={t('hours.openToggle')}
          hint={t('hours.openHint')}
          onChange={branch.toggleOpen}
        />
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
            <Button variant="secondary" onClick={branch.resume}>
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
                onClick={() => branch.pause(choice)}
              >
                {t(choice.labelKey)}
              </button>
            ))}
          </div>
        )}
      </section>

      <section className={styles.card} aria-labelledby="hours-week">
        <div className={styles.statusText}>
          <h2 className={styles.cardTitle} id="hours-week">
            {t('hours.weekTitle')}
          </h2>
          <p className={styles.cardHint}>{t('hours.weekHint')}</p>
        </div>

        <div className={styles.weekList}>
          {branch.days.map((day) => (
            <div key={day.key} className={styles.dayRow}>
              <span className={styles.dayName}>{t(day.labelKey)}</span>

              <div className={styles.times}>
                <label className={styles.timeLabel} htmlFor={`${day.key}-open`}>
                  {t('hours.from')}
                </label>
                <select
                  id={`${day.key}-open`}
                  className={styles.select}
                  value={day.opensAt}
                  disabled={day.closed}
                  aria-label={`${t('hours.from')} ${t(day.labelKey)}`}
                  onChange={(event) => branch.setDay(day.key, { opensAt: event.target.value })}
                >
                  {TIME_OPTIONS.map((option) => (
                    <option key={option} value={option}>
                      {formatHour(option, locale)}
                    </option>
                  ))}
                </select>

                <label className={styles.timeLabel} htmlFor={`${day.key}-close`}>
                  {t('hours.to')}
                </label>
                <select
                  id={`${day.key}-close`}
                  className={styles.select}
                  value={day.closesAt}
                  disabled={day.closed}
                  aria-label={`${t('hours.to')} ${t(day.labelKey)}`}
                  onChange={(event) => branch.setDay(day.key, { closesAt: event.target.value })}
                >
                  {TIME_OPTIONS.map((option) => (
                    <option key={option} value={option}>
                      {formatHour(option, locale)}
                    </option>
                  ))}
                </select>
              </div>

              <div className={styles.dayState}>
                <Toggle
                  checked={!day.closed}
                  label={t('hours.dayOpen')}
                  hint={t('hours.dayClosedHint', { day: t(day.labelKey) })}
                  onChange={() => branch.setDay(day.key, { closed: !day.closed })}
                />
              </div>
            </div>
          ))}
        </div>
      </section>

      {branch.dirty ? (
        <div className={styles.saveBar} role="status">
          <span className={styles.dirtyNote}>{t('hours.unsaved')}</span>
          <Button onClick={branch.save}>{t('hours.save')}</Button>
        </div>
      ) : null}
    </div>
  );
}
