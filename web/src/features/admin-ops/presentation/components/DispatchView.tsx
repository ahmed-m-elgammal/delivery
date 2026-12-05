'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { BarList } from '@/components/charts/BarList';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { InsightCard, InsightDetails, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { formatCount, formatDecimal, formatPartsLabel, formatPlural } from '@/lib/format';
import { hourlySeries, longestWaiting, peakHour } from '../../domain/ops-insight';
import { ridersNoteKey, ridersSupply, weekOrder } from '../../domain/dispatch';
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
  const peak = peakHour(gaps.byHour);
  const waiting = longestWaiting(gaps.unassigned);
  const points: ChartPoint[] = hourlySeries(gaps.byHour).map((row) => ({
    label: `${formatCount(row.hour, locale)}:00`,
    value: row.parts,
    secondary: row.unassigned,
    at: row.hour,
  }));
  const minuteValue = (value: number) => t('admin.ops.minutes', { value: formatDecimal(value, locale) });
  const supply = ridersSupply(gaps);
  const supplyNote = ridersNoteKey(gaps);

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.dispatch.subtitle')}</p>
      <div className={styles.periodRow}>
        <h2 className={styles.cardTitle}>{t('admin.dispatch.periodTitle')}</h2>
        <OpsPeriodSwitch period={state.period} onChange={state.setPeriod} />
      </div>

      <InsightCard title={t('admin.dispatch.demandTitle')} meta={t(`admin.ops.period.${gaps.period}`)}>
        <InsightLead
          lead={
            totalParts === 0
              ? t('admin.dispatch.noDemand')
              : t('admin.opsplain.dispatch.lead', {
                  parts: formatPartsLabel(totalParts, locale, t),
                  waiting: formatPlural(totalUnassigned, locale, t, {
                    one: 'admin.opsplain.dispatch.waitingOne',
                    two: 'admin.opsplain.dispatch.waitingTwo',
                    few: 'admin.opsplain.dispatch.waitingFew',
                    many: 'admin.opsplain.dispatch.waitingMany',
                  }),
                })
          }
          names={
            peak
              ? t('admin.opsplain.dispatch.peak', {
                  hour: `${formatCount(peak.hour, locale)}:00`,
                  count: formatPartsLabel(peak.parts, locale, t),
                })
              : null
          }
          means={t('admin.opsplain.dispatch.means')}
        />
        <InsightTiles>
          <InsightTile label={t('admin.dispatch.parts')} value={formatCount(totalParts, locale)} />
          <InsightTile label={t('admin.dispatch.unassignedInWindow')} value={formatCount(totalUnassigned, locale)} />
          <InsightTile
            label={t('admin.dispatch.ridersAvailable')}
            value={
              supply.known ? (
                formatCount(supply.value, locale)
              ) : (
                <span className={styles.missingFigure} aria-hidden="true">
                  —
                </span>
              )
            }
            hint={supplyNote ? t(supplyNote) : undefined}
          />
        </InsightTiles>
        {points.length > 1 ? (
          <AreaChart
            points={points}
            primaryName={t('admin.opsplain.dispatch.chartOrders')}
            secondaryName={t('admin.opsplain.dispatch.chartWaited')}
            formatValue={(value) => formatCount(value, locale)}
            formatSentenceCount={(value) => formatPartsLabel(value, locale, t)}
            unit="hour"
            showSummary={false}
          />
        ) : null}
        {gaps.held > 0 ? (
          <p className={styles.note}>{t('admin.dispatch.held', { count: formatCount(gaps.held, locale) })}</p>
        ) : null}
        <InsightDetails>
          <h3 className={styles.subTitle}>{t('admin.dispatch.byHour')}</h3>
          {supplyNote ? <p className={styles.note}>{t('admin.dispatch.ridersWhyLong')}</p> : null}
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
        </InsightDetails>
      </InsightCard>

      <InsightCard title={t('admin.dispatch.waitingTitle')} meta={t('admin.dispatch.asOf')}>
        {waiting.length === 0 ? (
          <EmptyState title={t('admin.dispatch.waitingEmpty')} hint={t('admin.dispatch.waitingEmptyHint')} />
        ) : (
          <>
            <InsightLead
              lead={t('admin.opsplain.dispatch.waiting', {
                count: formatPartsLabel(waiting.length, locale, t),
                longest: minutesText(waiting[0]?.ageMin ?? null, t, locale),
              })}
              means={t('admin.opsplain.dispatch.waitingMeans')}
            />
            <BarList
              items={waiting.slice(0, 8).map((row) => ({ id: row.partId, label: row.orderCode, value: row.ageMin }))}
              formatValue={minuteValue}
              emptyLabel={t('admin.dispatch.waitingEmpty')}
            />
            <InsightDetails>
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
            </InsightDetails>
          </>
        )}
      </InsightCard>
    </div>
  );
}
