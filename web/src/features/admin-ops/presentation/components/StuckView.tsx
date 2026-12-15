'use client';

import { BarList } from '@/components/charts/BarList';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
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
import { formatClock, formatCount, formatDecimal } from '@/lib/format';
import { stepLabelKey } from '@/lib/step-label';
import { liveMinutes, stuckByWaiting, stuckOrdersByOrder, worstStuck } from '../../domain/ops-insight';
import { stuckLead } from '../../domain/counts-copy';
import { minutesText } from '../cell-text';
import type { AdminStuckState } from '../useAdminStuck';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

/** Q11: what is stuck right now, how far past its limit, and who it waits on. */
export function StuckView({ state }: { state: AdminStuckState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }
  if (state.status === 'error' || !state.stuck) {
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

  const { asOf } = state.stuck;
  const now = useNow(CLOCK_TICK_MS);
  // every duration here counts from the same live clock as the rest of the
  // screen, never from the asOf the payload was measured at
  const rows = state.stuck.rows.map((row) => ({
    ...row,
    ageMin: liveMinutes(row.ageMin, asOf, now) ?? row.ageMin,
    stuckOverMin: liveMinutes(row.stuckOverMin, asOf, now) ?? row.stuckOverMin,
  }));
  // Orders, not parts: the headline and the tiles count stuck orders, and the
  // table below still lists every part so two problems in one order both show.
  const byOrder = stuckOrdersByOrder(rows);
  const counts = stuckByWaiting(byOrder);
  const worst = worstStuck(byOrder);
  const minuteValue = (value: number) => t('admin.ops.minutes', { value: formatDecimal(value, locale) });
  const ranked = [...byOrder].sort((a, b) => b.stuckOverMin - a.stuckOverMin).slice(0, 8);

  return (
    <div className={layout.page}>
      <div className={layout.toolbar}>
        <span className={layout.sectionMeta}>{t('admin.stuck.asOf', { time: formatClock(asOf, locale) })}</span>
        <div className={layout.toolbarEnd}>
          <Button variant="secondary" onClick={state.reload}>
            {t('admin.stuck.refresh')}
          </Button>
        </div>
      </div>

      {state.stale ? <AppStaleBanner /> : null}

      {rows.length === 0 ? (
        <EmptyState title={t('admin.stuck.empty')} hint={t('admin.stuck.emptyHint')} />
      ) : (
        <>
          <StatRow columns={4}>
            <StatTile
              label={t('admin.stuck.now')}
              value={formatCount(byOrder.length, locale)}
              tone="lead"
            />
            <StatTile
              label={t('admin.opsplain.stuck.onVendor')}
              value={formatCount(counts.vendor, locale)}
            />
            <StatTile
              label={t('admin.opsplain.stuck.onRider')}
              value={formatCount(counts.rider, locale)}
            />
            <StatTile
              label={t('admin.opsplain.stuck.onCustomer')}
              value={formatCount(counts.customer, locale)}
            />
          </StatRow>

          <InsightCard title={t('admin.stuck.title')} meta={t('admin.stuck.count', { count: byOrder.length })}>
            <p className={layout.sectionNote}>
              {stuckLead(t, locale, {
                stuck: byOrder.length,
                vendor: counts.vendor,
                rider: counts.rider,
                customer: counts.customer,
              })}
              {worst
                ? ` ${t('admin.opsplain.stuck.worst', {
                    code: worst.orderCode,
                    over: minutesText(worst.stuckOverMin, t, locale),
                    who: t(`admin.stuck.waitingMid.${worst.waitingOn}`),
                  })}`
                : ''}
            </p>

            <h3 className={layout.eyebrow}>{t('admin.opsplain.stuck.bars')}</h3>
            <BarList
              items={ranked.map((row) => ({
                id: row.partId,
                label: row.orderCode,
                value: row.stuckOverMin,
              }))}
              formatValue={minuteValue}
              emptyLabel={t('admin.stuck.empty')}
            />

            <Table label={t('admin.stuck.title')}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>{t('admin.stuck.colOrder')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.stuck.colStatus')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.stuck.colAge')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.stuck.colOver')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.stuck.colWaiting')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.stuck.colVendor')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.stuck.colRider')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.stuck.colAlert')}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {rows.map((row) => (
                  <TableRow key={row.partId}>
                    <TableRowHeader>{row.orderCode}</TableRowHeader>
                    <TableCell>{t(stepLabelKey(row.status))}</TableCell>
                    <TableCell numeric>{minutesText(row.ageMin, t, locale)}</TableCell>
                    <TableCell numeric>{minutesText(row.stuckOverMin, t, locale)}</TableCell>
                    <TableCell>{t(`admin.stuck.waiting.${row.waitingOn}`)}</TableCell>
                    <TableCell>{locale === 'ar' ? row.vendorAr : row.vendorEn}</TableCell>
                    <TableCell>{row.rider ?? t('admin.stuck.noRider')}</TableCell>
                    <TableCell>
                      {row.alertFiredAt ? formatClock(row.alertFiredAt, locale) : t('admin.stuck.noAlert')}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>

            <InsightDetails>
              <p className={layout.sectionNote}>{t('admin.stuck.note')}</p>
            </InsightDetails>
          </InsightCard>
        </>
      )}
    </div>
  );
}
