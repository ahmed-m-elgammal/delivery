'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { weekOrder } from '../../domain/dispatch';
import { stepLabelKey } from '@/lib/step-label';
import { minutesText } from '../cell-text';
import type { AdminDispatchState } from '../useAdminDispatch';
import { OpsPeriodSwitch } from './OpsPeriodSwitch';
import styles from './ops.module.css';

/** Q10: when orders come in, where they wait for a rider, and what supply we cannot see. */
export function DispatchView({ state }: { state: AdminDispatchState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error' || !state.gaps) {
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

  const { gaps } = state;
  const hours = weekOrder(gaps.byHour);
  const totalParts = hours.reduce((sum, row) => sum + row.parts, 0);
  const totalUnassigned = hours.reduce((sum, row) => sum + row.unassigned, 0);

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.dispatch.subtitle')}</p>
      <div className={styles.periodRow}>
        <h2 className={styles.cardTitle}>{t('admin.dispatch.periodTitle')}</h2>
        <OpsPeriodSwitch period={state.period} onChange={state.setPeriod} />
      </div>

      <section className={styles.card}>
        <header className={styles.cardHead}>
          <h2 className={styles.cardTitle}>{t('admin.dispatch.demandTitle')}</h2>
          <span className={styles.cardMeta}>{t(`admin.ops.period.${gaps.period}`)}</span>
        </header>
        <div className={styles.tiles}>
          <div className={styles.tile}>
            <span className={styles.tileLabel}>{t('admin.dispatch.parts')}</span>
            <span className={styles.tileValue}>{formatCount(totalParts, locale)}</span>
          </div>
          <div className={styles.tile}>
            <span className={styles.tileLabel}>{t('admin.dispatch.unassignedInWindow')}</span>
            <span className={styles.tileValue}>{formatCount(totalUnassigned, locale)}</span>
          </div>
          <div className={styles.tile}>
            <span className={styles.tileLabel}>{t('admin.dispatch.ridersAvailable')}</span>
            <span className={styles.tileValue}>
              {gaps.ridersAvailable === null ? (
                <span className={styles.needsData}>{t('admin.ops.needsData')}</span>
              ) : (
                formatCount(gaps.ridersAvailable, locale)
              )}
            </span>
          </div>
        </div>
        <p className={styles.note}>{t('admin.dispatch.ridersWhy')}</p>
        {gaps.held > 0 ? (
          <p className={styles.note}>{t('admin.dispatch.held', { count: formatCount(gaps.held, locale) })}</p>
        ) : null}

        <h3 className={styles.subTitle}>{t('admin.dispatch.byHour')}</h3>
        {hours.length === 0 ? (
          <p className={styles.hint}>{t('admin.dispatch.noDemand')}</p>
        ) : (
          <div className={styles.tableWrap}>
            <table className={styles.table}>
              <thead>
                <tr>
                  <th scope="col">{t('admin.dispatch.colDay')}</th>
                  <th scope="col">{t('admin.dispatch.colHour')}</th>
                  <th scope="col">{t('admin.dispatch.parts')}</th>
                  <th scope="col">{t('admin.dispatch.colUnassigned')}</th>
                  <th scope="col">{t('admin.dispatch.colAssignMed')}</th>
                </tr>
              </thead>
              <tbody>
                {hours.map((row) => (
                  <tr key={`${row.dow}-${row.hour}`}>
                    <th scope="row">{t(`admin.dispatch.dow.${row.dow}`)}</th>
                    <td>{formatCount(row.hour, locale)}:00</td>
                    <td>{formatCount(row.parts, locale)}</td>
                    <td>{formatCount(row.unassigned, locale)}</td>
                    <td>{minutesText(row.assignMedMin, t, locale)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section className={styles.card}>
        <header className={styles.cardHead}>
          <h2 className={styles.cardTitle}>{t('admin.dispatch.waitingTitle')}</h2>
          <span className={styles.cardMeta}>{t('admin.dispatch.asOf')}</span>
        </header>
        {gaps.unassigned.length === 0 ? (
          <EmptyState title={t('admin.dispatch.waitingEmpty')} hint={t('admin.dispatch.waitingEmptyHint')} />
        ) : (
          <div className={styles.tableWrap}>
            <table className={styles.table}>
              <thead>
                <tr>
                  <th scope="col">{t('admin.dispatch.colOrder')}</th>
                  <th scope="col">{t('admin.dispatch.colStatus')}</th>
                  <th scope="col">{t('admin.dispatch.colVendor')}</th>
                  <th scope="col">{t('admin.dispatch.colAge')}</th>
                </tr>
              </thead>
              <tbody>
                {gaps.unassigned.map((row) => (
                  <tr key={row.partId}>
                    <th scope="row">{row.orderCode}</th>
                    <td>{t(stepLabelKey(row.status))}</td>
                    <td>{locale === 'ar' ? row.vendorAr : row.vendorEn}</td>
                    <td>{minutesText(row.ageMin, t, locale)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
