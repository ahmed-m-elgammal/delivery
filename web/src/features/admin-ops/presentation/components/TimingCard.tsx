'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { timingIsEmpty, type OpsTiming } from '../../domain/ops';
import { minutesText, percentText } from '../cell-text';
import styles from './ops.module.css';
import { TimingTable } from './TimingTable';

/** Q7: how long each stage takes, and how much of it runs late. */
export function TimingCard({ timing }: { timing: OpsTiming }) {
  const { t, locale } = useI18n();
  const overall = timing.overall;

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.ops.timing.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.ops.period.${timing.period}`)}</span>
      </header>

      {timingIsEmpty(timing) || !overall ? (
        <EmptyState title={t('admin.ops.timing.empty')} hint={t('admin.ops.timing.emptyHint')} />
      ) : (
        <>
          <div className={styles.tiles}>
            <div className={styles.tile}>
              <span className={styles.tileLabel}>{t('admin.ops.timing.delivered')}</span>
              <span className={styles.tileValue}>{formatCount(overall.delivered, locale)}</span>
            </div>
            <div className={styles.tile}>
              <span className={styles.tileLabel}>{t('admin.ops.timing.totalMed')}</span>
              <span className={styles.tileValue}>{minutesText(overall.totalMed, t, locale)}</span>
            </div>
            <div className={styles.tile}>
              <span className={styles.tileLabel}>{t('admin.ops.timing.totalP90')}</span>
              <span className={styles.tileValue}>{minutesText(overall.totalP90, t, locale)}</span>
            </div>
            <div className={styles.tile}>
              <span className={styles.tileLabel}>{t('admin.ops.timing.late')}</span>
              <span className={styles.tileValue}>{percentText(overall.lateShare, t, locale)}</span>
            </div>
          </div>

          <p className={styles.note}>
            {t('admin.ops.timing.thresholds', {
              accept: minutesText(timing.lateAcceptMin, t, locale),
              delivery: minutesText(timing.lateDeliveryMin, t, locale),
              grace: minutesText(timing.latePrepGraceMin, t, locale),
            })}
          </p>
          <p className={styles.note}>
            {t('admin.ops.timing.shares', {
              accept: percentText(overall.acceptLateShare, t, locale),
              vendor: percentText(overall.vendorLateShare, t, locale),
              rider: percentText(overall.riderLateShare, t, locale),
            })}
          </p>

          <h3 className={styles.subTitle}>{t('admin.ops.timing.byDay')}</h3>
          <TimingTable rows={timing.byDay} firstColumn="day" />

          <h3 className={styles.subTitle}>{t('admin.ops.timing.byVendor')}</h3>
          <TimingTable
            rows={timing.byVendor.map((row) => ({ ...row, name: locale === 'ar' ? row.nameAr : row.nameEn }))}
            firstColumn="name"
          />

          <h3 className={styles.subTitle}>{t('admin.ops.timing.byRider')}</h3>
          <TimingTable rows={timing.byRider} firstColumn="name" />
        </>
      )}
    </section>
  );
}
