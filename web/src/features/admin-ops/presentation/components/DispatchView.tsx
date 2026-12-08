'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { BarList } from '@/components/charts/BarList';
import { ordersHref } from '@/components/ui/admin-links';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { DrillLink } from '@/components/ui/DrillLink';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { useNow } from '@/features/orders/presentation/useNow';
import { InsightCard, InsightDetails, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { formatCount, formatDecimal } from '@/lib/format';
import { hourlySeries, liveMinutes, splitWaiting, waitingParts } from '../../domain/ops-insight';
import { ridersNoteKey, ridersSupply, weekOrder } from '../../domain/dispatch';
import { dispatchLead, dispatchPeak, dispatchUnmeasured, dispatchWaiting, heldCount } from '../../domain/counts-copy';
import { stepLabelKey } from '@/lib/step-label';
import { minutesText } from '../cell-text';
import type { AdminDispatchState } from '../useAdminDispatch';
import { OpsPeriodSwitch } from './OpsPeriodSwitch';
import styles from './ops.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;
// A copy of the cap in supabase/migrations/0095, which is `limit 200` on the
// waiting list. The two must move together: change one and change the other.
// A payload from before 0135 carries no total, so the only honest reading of a
// full 200-row list is that it may be cut, and a three-row list from that
// payload is not evidence of a cut. If 0095's cap rises and this stays, the
// screen goes quiet on a cut list during a web-before-database deploy.
const WAITING_LIST_CAP = 200;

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
  const now = useNow(CLOCK_TICK_MS);
  // a waiting order's age counts from this screen's live clock, not from the
  // asOf the payload was measured at
  const unassigned = gaps.unassigned.map((row) => ({ ...row, ageMin: liveMinutes(row.ageMin, gaps.asOf, now) }));
  const hours = weekOrder(gaps.byHour);
  const totalParts = hours.reduce((sum, row) => sum + row.parts, 0);
  const waiting = splitWaiting(unassigned);
  // how many parts wait in the window, when the server said; older answers did not
  const waitingTotalCount = gaps.unassignedTotal ?? null;
  // the server's count is the number, so the tile, the lead and the line under
  // the list cannot disagree. The old arithmetic (parts waiting on a rider in
  // the measured slice) only runs on a payload from before 0135.
  const waitingTotal = gaps.unassignedTotal ?? waitingParts(gaps.byHour, unassigned);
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

      {state.stale ? <AppStaleBanner /> : null}

      <InsightCard title={t('admin.dispatch.demandTitle')} meta={t(`admin.ops.period.${gaps.period}`)}>
        <InsightLead
          lead={
            totalParts === 0
              ? t('admin.dispatch.noDemand')
              : dispatchLead(t, locale, totalParts, waitingTotal)
          }
          means={t('admin.opsplain.dispatch.means')}
        />
        <InsightTiles>
          <InsightTile label={t('admin.dispatch.parts')} value={formatCount(totalParts, locale)} />
          <InsightTile label={t('admin.dispatch.unassignedInWindow')} value={formatCount(waitingTotal, locale)} />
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
            unit="hour"
            peakSentence={(hour, count) => dispatchPeak(t, locale, hour, count)}
          />
        ) : null}
        {points.length > 1 ? <p className={styles.note}>{t('admin.dispatch.chartBases')}</p> : null}
        {gaps.held > 0 ? (
          <p className={styles.note}>{heldCount(t, locale, gaps.held)}</p>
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
        {waiting.known.length === 0 && waiting.unmeasured === 0 ? (
          <EmptyState title={t('admin.dispatch.waitingEmpty')} hint={t('admin.dispatch.waitingEmptyHint')} />
        ) : (
          <>
            {waiting.known.length === 0 ? (
              // every part here is waiting on a clock nobody started: say so
              // instead of drawing an empty chart under a count of zero
              <p className={styles.note}>{dispatchUnmeasured(t, locale, waiting.unmeasured)}</p>
            ) : (
              <>
                <InsightLead
                  lead={dispatchWaiting(
                    t,
                    locale,
                    waitingTotal,
                    minutesText(waiting.known[0]?.ageMin ?? null, t, locale),
                  )}
                  means={t('admin.opsplain.dispatch.waitingMeans')}
                />
                <BarList
                  items={waiting.known
                    .slice(0, 8)
                    .map((row) => ({ id: row.partId, label: row.orderCode, value: row.ageMin as number }))}
                  formatValue={minuteValue}
                  emptyLabel={t('admin.dispatch.waitingEmpty')}
                />
                {waiting.unmeasured > 0 ? (
                  <p className={styles.note}>{dispatchUnmeasured(t, locale, waiting.unmeasured)}</p>
                ) : null}
              </>
            )}
            <InsightDetails>
              <p className={styles.note}>{t('admin.dispatch.rowsAreParts')}</p>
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
                {unassigned.map((row) => (
                  <tr key={row.partId}>
                    <th scope="row">
                      <DrillLink href={ordersHref({ q: row.orderCode })}>{row.orderCode}</DrillLink>
                    </th>
                    <td>{t(stepLabelKey(row.status))}</td>
                    <td>{locale === 'ar' ? row.vendorAr : row.vendorEn}</td>
                    <td>
                      {row.ageMin === null
                        ? t('admin.dispatch.waitUnknown')
                        : minutesText(row.ageMin, t, locale)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
            </InsightDetails>
            {/* the tile above counts every waiting part in the window; this list
                is sliced by the server, so it says how much of it is on screen */}
            {(waitingTotalCount === null && unassigned.length >= WAITING_LIST_CAP) ||
            (waitingTotalCount !== null && waitingTotalCount > unassigned.length) ? (
              <p className={styles.note}>
                {waitingTotalCount === null
                  ? t('list.capped.maybeMore')
                  : t('list.capped.of', { shown: unassigned.length, total: waitingTotalCount })}
              </p>
            ) : null}
          </>
        )}
      </InsightCard>
    </div>
  );
}
