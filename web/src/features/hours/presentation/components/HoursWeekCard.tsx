'use client';

import { Toggle } from '@/components/ui/Toggle';
import { formatHour, timeOptions } from '@/features/branch/domain/branch-status';
import { useI18n } from '@/i18n';
import { useBranchStatus } from '../BranchStatusProvider';
import styles from './hours.module.css';

const TIME_OPTIONS = timeOptions();

/**
 * The week the branch trades. Each day is one window, Cairo time; a closing
 * time earlier than the opening time runs past midnight. A day the table holds
 * more than one window for says so, because saving replaces it with the one
 * window on this screen.
 */
export function HoursWeekCard() {
  const { t, locale } = useI18n();
  const branch = useBranchStatus();
  const splitNames = branch.split
    .map((key) => t(`hours.day.${key}`))
    .join(locale === 'ar' ? '، ' : ', ');

  return (
    <section className={styles.card} aria-labelledby="hours-week">
      <div className={styles.statusText}>
        <h2 className={styles.cardTitle} id="hours-week">
          {t('hours.weekTitle')}
        </h2>
        <p className={styles.cardHint}>{t('hours.weekHint')}</p>
      </div>

      {branch.loading ? (
        <p className={styles.cardHint}>{t('hours.loading')}</p>
      ) : (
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
      )}

      {branch.split.length > 0 ? (
        <p className={styles.warning} role="status">
          {t('hours.splitWarning', { days: splitNames })}
        </p>
      ) : null}
    </section>
  );
}
