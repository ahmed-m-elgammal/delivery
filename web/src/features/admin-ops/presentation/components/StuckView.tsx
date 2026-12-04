'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatClock } from '@/lib/format';
import { stepLabelKey } from '@/lib/step-label';
import { minutesText } from '../cell-text';
import type { AdminStuckState } from '../useAdminStuck';
import styles from './ops.module.css';

/** Q11: what is stuck right now, how far past its limit, and who it waits on. */
export function StuckView({ state }: { state: AdminStuckState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error' || !state.stuck) {
    return (
      <div className={styles.page}>
        <EmptyState
          title={t(state.failure === 'notAllowed' ? 'admin.ops.notAllowed' : 'admin.ops.error')}
          hint={t(state.failure === 'notAllowed' ? 'admin.ops.notAllowedHint' : 'admin.ops.errorHint')}
        />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  const { rows, asOf } = state.stuck;

  return (
    <div className={styles.page}>
      <div className={styles.periodRow}>
        <p className={styles.note}>{t('admin.stuck.subtitle')}</p>
        <div className={styles.periodSwitch}>
          <span className={styles.cardMeta}>{t('admin.stuck.asOf', { time: formatClock(asOf, locale) })}</span>
          <Button variant="secondary" onClick={state.reload}>
            {t('admin.stuck.refresh')}
          </Button>
        </div>
      </div>

      {rows.length === 0 ? (
        <EmptyState title={t('admin.stuck.empty')} hint={t('admin.stuck.emptyHint')} />
      ) : (
        <section className={styles.card}>
          <header className={styles.cardHead}>
            <h2 className={styles.cardTitle}>{t('admin.stuck.title')}</h2>
            <span className={styles.cardMeta}>{t('admin.stuck.count', { count: rows.length })}</span>
          </header>
          <div className={styles.tableWrap}>
            <table className={styles.table}>
              <thead>
                <tr>
                  <th scope="col">{t('admin.stuck.colOrder')}</th>
                  <th scope="col">{t('admin.stuck.colStatus')}</th>
                  <th scope="col">{t('admin.stuck.colAge')}</th>
                  <th scope="col">{t('admin.stuck.colOver')}</th>
                  <th scope="col">{t('admin.stuck.colWaiting')}</th>
                  <th scope="col">{t('admin.stuck.colVendor')}</th>
                  <th scope="col">{t('admin.stuck.colRider')}</th>
                  <th scope="col">{t('admin.stuck.colAlert')}</th>
                </tr>
              </thead>
              <tbody>
                {rows.map((row) => (
                  <tr key={row.partId}>
                    <th scope="row">{row.orderCode}</th>
                    <td>{t(stepLabelKey(row.status))}</td>
                    <td>{minutesText(row.ageMin, t, locale)}</td>
                    <td>{minutesText(row.stuckOverMin, t, locale)}</td>
                    <td>{t(`admin.stuck.waiting.${row.waitingOn}`)}</td>
                    <td>{locale === 'ar' ? row.vendorAr : row.vendorEn}</td>
                    <td>{row.rider ?? t('admin.stuck.noRider')}</td>
                    <td>
                      {row.alertFiredAt ? formatClock(row.alertFiredAt, locale) : t('admin.stuck.noAlert')}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className={styles.note}>{t('admin.stuck.note')}</p>
        </section>
      )}
    </div>
  );
}
