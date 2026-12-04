'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { TextField } from '@/components/ui/TextField';
import { formatDay } from '@/lib/format';
import { useI18n } from '@/i18n';
import { cairoDayIso } from '../../domain/hours';
import { useBranchStatus } from '../BranchStatusProvider';
import { todayInCairo } from '../useHoursEditor';
import styles from './hours.module.css';

/**
 * Holidays and one-off closures. A closure carries a start and an end, so it
 * ends by itself: nobody has to remember to switch the branch back on.
 */
export function HoursClosuresCard() {
  const { t, locale } = useI18n();
  const branch = useBranchStatus();
  const [startDay, setStartDay] = useState(todayInCairo);
  const [endDay, setEndDay] = useState(todayInCairo);
  const [reasonAr, setReasonAr] = useState('');
  const [reasonEn, setReasonEn] = useState('');

  const range = (startsAt: string, endsAt: string) => {
    // a closure covers whole Cairo days: the end instant is the midnight after
    // the last closed day
    const first = cairoDayIso(new Date(startsAt).getTime());
    const lastDay = cairoDayIso(new Date(endsAt).getTime() - 1);
    return first === lastDay
      ? formatDay(first, locale)
      : t('hours.closures.range', {
          from: formatDay(first, locale),
          to: formatDay(lastDay, locale),
        });
  };

  const add = async () => {
    const done = await branch.addClosure({ startDay, endDay, reasonAr, reasonEn });
    if (!done) return;
    setReasonAr('');
    setReasonEn('');
  };

  return (
    <section className={styles.card} aria-labelledby="hours-closures">
      <div className={styles.statusText}>
        <h2 className={styles.cardTitle} id="hours-closures">
          {t('hours.closures.title')}
        </h2>
        <p className={styles.cardHint}>{t('hours.closures.hint')}</p>
      </div>

      {branch.closures.length === 0 ? (
        <EmptyState
          title={t('hours.closures.empty')}
          hint={t('hours.closures.emptyHint')}
        />
      ) : (
        <ul className={styles.closureList}>
          {branch.closures.map((closure) => (
            <li key={closure.id} className={styles.closureRow}>
              <div className={styles.closureText}>
                <span className={styles.closureRange}>{range(closure.startsAt, closure.endsAt)}</span>
                <span className={styles.closureReason}>
                  {(locale === 'ar' ? closure.reasonAr || closure.reasonEn : closure.reasonEn || closure.reasonAr)
                    || t('hours.closures.noReason')}
                </span>
              </div>
              <Button
                variant="ghost"
                disabled={branch.busyClosureId === closure.id}
                onClick={() => void branch.removeClosure(closure.id)}
              >
                {branch.busyClosureId === closure.id ? t('hours.closures.removing') : t('hours.closures.remove')}
              </Button>
            </li>
          ))}
        </ul>
      )}

      <div className={styles.closureForm}>
        <div className={styles.closureDates}>
          <TextField
            label={t('hours.closures.start')}
            type="date"
            value={startDay}
            onChange={(event) => {
              setStartDay(event.target.value);
              if (endDay < event.target.value) setEndDay(event.target.value);
            }}
          />
          <TextField
            label={t('hours.closures.end')}
            type="date"
            value={endDay}
            min={startDay}
            onChange={(event) => setEndDay(event.target.value)}
          />
        </div>
        <TextField
          label={t('hours.closures.reasonAr')}
          value={reasonAr}
          maxLength={80}
          dir="rtl"
          onChange={(event) => setReasonAr(event.target.value)}
        />
        <TextField
          label={t('hours.closures.reasonEn')}
          value={reasonEn}
          maxLength={80}
          dir="ltr"
          onChange={(event) => setReasonEn(event.target.value)}
        />
        <Button className={styles.closureSubmit} onClick={() => void add()}>
          {t('hours.closures.add')}
        </Button>
      </div>
    </section>
  );
}
