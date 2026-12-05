'use client';

import { BarList } from '@/components/charts/BarList';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { useNow } from '@/features/orders/presentation/useNow';
import { InsightCard, InsightDetails, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { formatClock, formatCount, formatDecimal } from '@/lib/format';
import { liveMinutes, stuckByWaiting, stuckOrdersByOrder, worstStuck } from '../../domain/ops-insight';
import { stuckLead } from '../../domain/counts-copy';
import { stepLabelKey } from '@/lib/step-label';
import { minutesText } from '../cell-text';
import type { AdminStuckState } from '../useAdminStuck';
import styles from './ops.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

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

      {state.stale ? <AppStaleBanner /> : null}

      {rows.length === 0 ? (
        <EmptyState title={t('admin.stuck.empty')} hint={t('admin.stuck.emptyHint')} />
      ) : (
        <InsightCard title={t('admin.stuck.title')} meta={t('admin.stuck.count', { count: byOrder.length })}>
          <InsightLead
            lead={stuckLead(t, locale, {
              stuck: byOrder.length,
              vendor: counts.vendor,
              rider: counts.rider,
              customer: counts.customer,
            })}
            names={
              worst
                ? t('admin.opsplain.stuck.worst', {
                    code: worst.orderCode,
                    over: minutesText(worst.stuckOverMin, t, locale),
                    who: t(`admin.stuck.waitingMid.${worst.waitingOn}`),
                  })
                : null
            }
            means={t('admin.opsplain.stuck.means')}
          />
          <InsightTiles>
            <InsightTile label={t('admin.opsplain.stuck.onVendor')} value={formatCount(counts.vendor, locale)} />
            <InsightTile label={t('admin.opsplain.stuck.onRider')} value={formatCount(counts.rider, locale)} />
            <InsightTile label={t('admin.opsplain.stuck.onCustomer')} value={formatCount(counts.customer, locale)} />
          </InsightTiles>
          <h3 className={styles.subTitle}>{t('admin.opsplain.stuck.bars')}</h3>
          <BarList
            items={ranked.map((row) => ({ id: row.partId, label: row.orderCode, value: row.stuckOverMin }))}
            formatValue={minuteValue}
            emptyLabel={t('admin.stuck.empty')}
          />
          <InsightDetails>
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
          </InsightDetails>
        </InsightCard>
      )}
    </div>
  );
}
