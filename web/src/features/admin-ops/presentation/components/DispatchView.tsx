'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { BarList } from '@/components/charts/BarList';
import { ordersHref } from '@/components/ui/admin-links';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { DrillLink } from '@/components/ui/DrillLink';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
  TableRowHeader,
} from '@/components/ui/Table';
import { InsightCard, InsightDetails } from '@/components/insight/Insight';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { useNow } from '@/features/orders/presentation/useNow';
import { formatCount, formatDecimal } from '@/lib/format';
import { stepLabelKey } from '@/lib/step-label';
import { hourlySeries, liveMinutes, splitWaiting, waitingParts } from '../../domain/ops-insight';
import { ridersNoteKey, ridersSupply, weekOrder } from '../../domain/dispatch';
import {
  dispatchLead,
  dispatchPeak,
  dispatchUnmeasured,
  dispatchWaiting,
  heldCount,
} from '../../domain/counts-copy';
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
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }
  if (state.status === 'error' || !state.gaps) {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t(state.failure === 'notAllowed' ? 'admin.ops.notAllowed' : 'admin.ops.error')}
          hint={t(state.failure === 'notAllowed' ? 'admin.ops.notAllowedHint' : 'admin.ops.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const { gaps } = state;
  const now = useNow(CLOCK_TICK_MS);
  // a waiting order's age counts from this screen's live clock, not from the
  // asOf the payload was measured at
  const unassigned = gaps.unassigned.map((row) => ({
    ...row,
    ageMin: liveMinutes(row.ageMin, gaps.asOf, now),
  }));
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
    <div className={layout.page}>
      <div className={layout.toolbar}>
        <OpsPeriodSwitch period={state.period} onChange={state.setPeriod} />
        <div className={layout.toolbarEnd}>
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        </div>
      </div>

      {state.stale ? <AppStaleBanner /> : null}

      <StatRow columns={4}>
        <StatTile
          label={t('admin.dispatch.parts')}
          value={formatCount(totalParts, locale)}
          tone="lead"
        />
        <StatTile
          label={t('admin.dispatch.unassignedInWindow')}
          value={formatCount(waitingTotal, locale)}
          tone={waitingTotal > 0 ? 'alert' : 'default'}
        />
        <StatTile
          label={t('admin.dispatch.heldOrders')}
          // The figure and the list share one read (0201): pressing it opens
          // exactly the orders it counted, however many pages of ordinary
          // orders sit around them. Null means the read failed, so the tile
          // shows nothing rather than a number it cannot stand behind.
          value={
            gaps.heldOrders === undefined || gaps.heldOrders === null ? (
              <span className={styles.missingFigure} aria-hidden="true">
                &mdash;
              </span>
            ) : (
              <DrillLink href={ordersHref({ held: true })}>
                {formatCount(gaps.heldOrders, locale)}
              </DrillLink>
            )
          }
          tone={(gaps.heldOrders ?? 0) > 0 ? 'alert' : 'default'}
          hint={t('admin.dispatch.heldOrdersHint')}
        />
        <StatTile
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
      </StatRow>

      <InsightCard title={t('admin.dispatch.demandTitle')} meta={t(`admin.ops.period.${gaps.period}`)}>
        <p className={layout.sectionNote}>
          {totalParts === 0 ? t('admin.dispatch.noDemand') : dispatchLead(t, locale, totalParts, waitingTotal)}
        </p>
        {points.length > 1 ? (
          <AreaChart
            points={points}
            primaryName={t('admin.opsplain.dispatch.chartOrders')}
            secondaryName={t('admin.opsplain.dispatch.chartWaited')}
            formatValue={(value) => formatCount(value, locale)}
            unit="hour"
            peakSentence={(hour, count) => dispatchPeak(t, locale, hour, count)}
            size="main"
          />
        ) : null}
        {points.length > 1 ? (
          <p className={layout.sectionNote}>{t('admin.dispatch.chartBases')}</p>
        ) : null}
        {gaps.held > 0 ? <p className={layout.sectionNote}>{heldCount(t, locale, gaps.held)}</p> : null}
        <InsightDetails>
          <h3 className={layout.eyebrow}>{t('admin.dispatch.byHour')}</h3>
          {supplyNote ? <p className={layout.sectionNote}>{t('admin.dispatch.ridersWhyLong')}</p> : null}
          {hours.length === 0 ? (
            <p className={styles.hint}>{t('admin.dispatch.noDemand')}</p>
          ) : (
            <Table plain label={t('admin.dispatch.byHour')}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>{t('admin.dispatch.colDay')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.dispatch.colHour')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.dispatch.parts')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.dispatch.colUnassigned')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.dispatch.colAssignMed')}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {hours.map((row) => (
                  <TableRow key={`${row.dow}-${row.hour}`}>
                    <TableRowHeader>{t(`admin.dispatch.dow.${row.dow}`)}</TableRowHeader>
                    <TableCell numeric>{`${formatCount(row.hour, locale)}:00`}</TableCell>
                    <TableCell numeric>{formatCount(row.parts, locale)}</TableCell>
                    <TableCell numeric>{formatCount(row.unassigned, locale)}</TableCell>
                    <TableCell numeric>{minutesText(row.assignMedMin, t, locale)}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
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
              <p className={layout.sectionNote}>{dispatchUnmeasured(t, locale, waiting.unmeasured)}</p>
            ) : (
              <>
                <p className={layout.sectionNote}>
                  {dispatchWaiting(
                    t,
                    locale,
                    waitingTotal,
                    minutesText(waiting.known[0]?.ageMin ?? null, t, locale),
                  )}
                </p>
                <BarList
                  items={waiting.known
                    .slice(0, 8)
                    .map((row) => ({ id: row.partId, label: row.orderCode, value: row.ageMin as number }))}
                  formatValue={minuteValue}
                  emptyLabel={t('admin.dispatch.waitingEmpty')}
                />
                {waiting.unmeasured > 0 ? (
                  <p className={layout.sectionNote}>{dispatchUnmeasured(t, locale, waiting.unmeasured)}</p>
                ) : null}
              </>
            )}
            <InsightDetails>
              <p className={layout.sectionNote}>{t('admin.dispatch.rowsAreParts')}</p>
              <Table plain label={t('admin.dispatch.waitingTitle')}>
                <TableHead>
                  <TableRow>
                    <TableHeaderCell>{t('admin.dispatch.colOrder')}</TableHeaderCell>
                    <TableHeaderCell>{t('admin.dispatch.colStatus')}</TableHeaderCell>
                    <TableHeaderCell>{t('admin.dispatch.colVendor')}</TableHeaderCell>
                    <TableHeaderCell numeric>{t('admin.dispatch.colAge')}</TableHeaderCell>
                  </TableRow>
                </TableHead>
                <TableBody>
                  {unassigned.map((row) => (
                    <TableRow key={row.partId}>
                      <TableRowHeader>
                        <DrillLink href={ordersHref({ q: row.orderCode })}>{row.orderCode}</DrillLink>
                      </TableRowHeader>
                      <TableCell>{t(stepLabelKey(row.status))}</TableCell>
                      <TableCell>{locale === 'ar' ? row.vendorAr : row.vendorEn}</TableCell>
                      <TableCell numeric>
                        {row.ageMin === null
                          ? t('admin.dispatch.waitUnknown')
                          : minutesText(row.ageMin, t, locale)}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </InsightDetails>
            {/* the tile above counts every waiting part in the window; this list
                is sliced by the server, so it says how much of it is on screen */}
            {(waitingTotalCount === null && unassigned.length >= WAITING_LIST_CAP) ||
            (waitingTotalCount !== null && waitingTotalCount > unassigned.length) ? (
              <p className={layout.sectionNote}>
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
