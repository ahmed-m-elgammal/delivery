'use client';

import { ordersHref } from '@/components/ui/admin-links';
import { Button } from '@/components/ui/Button';
import { DrillLink } from '@/components/ui/DrillLink';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconChart } from '@/components/ui/icons';
import { Skeleton } from '@/components/ui/Skeleton';
import { InsightCard, InsightTable } from '@/components/insight/Insight';
import { PriceLabel } from '@/components/ui/PriceLabel';
import layout from '@/components/ui/layout.module.css';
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
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t('admin.overview.error')}
          hint={t('admin.overview.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const { today, recentDays } = state.overview;
  const hasOrders = recentDays.some((day) => day.placed > 0);
  if (!hasOrders) {
    return (
      <div className={layout.page}>
        <EmptyState
          icon={<IconChart size="md" />}
          title={t('admin.overview.empty')}
          hint={t('admin.overview.emptyHint')}
        />
      </div>
    );
  }

  return (
    <div className={layout.page}>
      <OverviewInsight overview={state.overview} />

      <InsightCard
        title={t('admin.overview.recentTitle')}
        actions={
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
        }
      >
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
                  {/* sales is items_total before discount and fees, while the cards
                      show total_payable: a link that cannot reconcile is worse than
                      none, so this number stays plain */}
                  <PriceLabel piasters={day.salesPiasters} />
                </td>
                <td>
                  <PriceLabel piasters={day.incomePiasters} />
                </td>
              </tr>
            ))}
          </tbody>
        </InsightTable>
        <p className={styles.swipeHint}>{t('admin.overview.swipeHint')}</p>
        <p className={styles.hint}>{t('admin.overview.rulesHint')}</p>
      </InsightCard>
    </div>
  );
}
