'use client';

import { ordersHref } from '@/components/ui/admin-links';
import { Button } from '@/components/ui/Button';
import { DrillLink } from '@/components/ui/DrillLink';
import { EmptyState } from '@/components/ui/EmptyState';
import { InsightCard, InsightDetails, InsightTable } from '@/components/insight/Insight';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { downloadCsv } from '@/lib/csv';
import { formatCount, formatDate } from '@/lib/format';
import { overviewCsv } from '../../domain/overview-csv';
import type { AdminOverviewState } from '../useAdminOverview';
import { OverviewInsight } from './OverviewInsight';
import styles from './overview.module.css';

export function OverviewView({ state }: { state: AdminOverviewState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.overview.error')} hint={t('admin.overview.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  const { today, recentDays } = state.overview;
  const hasOrders = recentDays.some((day) => day.placed > 0);
  if (!hasOrders) {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.overview.empty')} hint={t('admin.overview.emptyHint')} />
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.overview.subtitle', { date: formatDate(today.day, locale) })}</p>

      <OverviewInsight overview={state.overview} />

      <InsightCard title={t('admin.overview.recentTitle')}>
        <InsightDetails>
          <InsightTable>
            <thead>
              <tr>
                <th scope="col">{t('admin.overview.colDay')}</th>
                <th scope="col">{t('admin.overview.colPlaced')}</th>
                <th scope="col">{t('admin.overview.colDelivered')}</th>
                <th scope="col">{t('admin.overview.colSales')}</th>
                <th scope="col">{t('admin.overview.colIncome')}</th>
              </tr>
            </thead>
            <tbody>
              {recentDays.map((day) => (
                <tr key={day.day}>
                  <th scope="row">{formatDate(day.day, locale)}</th>
                  <td>
                    <DrillLink href={ordersHref({ from: day.day, to: day.day })}>
                      {formatCount(day.placed, locale)}
                    </DrillLink>
                  </td>
                  <td>
                    {/* delivered is orders.derived_status = 'delivered' (0063), the same
                        rows the orders list shows for that status */}
                    <DrillLink href={ordersHref({ from: day.day, to: day.day, status: 'delivered' })}>
                      {formatCount(day.delivered, locale)}
                    </DrillLink>
                  </td>
                  <td>
                    {/* sales sums the delivered orders of the day (0063): the same rows again */}
                    <DrillLink href={ordersHref({ from: day.day, to: day.day, status: 'delivered' })}>
                      <PriceLabel piasters={day.salesPiasters} />
                    </DrillLink>
                  </td>
                  <td>
                    <PriceLabel piasters={day.incomePiasters} />
                  </td>
                </tr>
              ))}
            </tbody>
          </InsightTable>
          <p className={styles.swipeHint}>{t('admin.overview.swipeHint')}</p>
        </InsightDetails>
        <Button
          variant="secondary"
          onClick={() =>
            downloadCsv(
              `marketak-overview-${today.day}.csv`,
              overviewCsv(state.overview, [
                t('admin.overview.csv.day'),
                t('admin.overview.csv.placed'),
                t('admin.overview.csv.open'),
                t('admin.overview.csv.delivered'),
                t('admin.overview.csv.lost'),
                t('admin.overview.csv.sales'),
                t('admin.overview.csv.fees'),
                t('admin.overview.csv.income'),
              ]),
            )
          }
        >
          {t('admin.overview.csv.download')}
        </Button>
        <p className={styles.hint}>{t('admin.overview.rulesHint')}</p>
      </InsightCard>
    </div>
  );
}
