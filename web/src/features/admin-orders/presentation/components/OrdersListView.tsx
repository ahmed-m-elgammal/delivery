'use client';

import { BarList } from '@/components/charts/BarList';
import { InsightCard, InsightLead } from '@/components/insight/Insight';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatCount, minutesSince } from '@/lib/format';
import { useNow } from '@/features/orders/presentation/useNow';
import { vendorLabel } from '../../domain/orders';
import { oldestOpen, statusCounts } from '../plain-orders';
import type { AdminOrdersState } from '../useAdminOrders';
import { OrdersSearchBar } from './OrdersSearchBar';
import { OrderCard } from './OrderCard';
import styles from './orders-list.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

export function OrdersListView({ state }: { state: AdminOrdersState }) {
  const { t, locale } = useI18n();
  const now = useNow(CLOCK_TICK_MS);

  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.orders.error')} hint={t('admin.orders.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  const filters = [{ code: null, labelKey: 'admin.orders.allStatuses' }, ...state.steps];
  const counts = statusCounts(state.rows, state.steps);
  const parts = counts
    .map((row) => `${formatCount(row.count, locale)} ${t(row.labelKey)}`)
    .join(locale === 'ar' ? '، ' : ', ');
  const bars = counts.map((row) => ({ id: row.code, label: t(row.labelKey), value: row.count }));
  const oldest = oldestOpen(state.rows, state.steps);

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.orders.subtitle')}</p>

      <InsightCard title={t('admin.plain.orders.summaryTitle')}>
        <InsightLead
          lead={t(parts ? 'admin.plain.orders.lead' : 'admin.plain.orders.leadEmpty', { parts })}
          names={
            oldest
              ? t('admin.plain.orders.oldest', {
                  code: oldest.code,
                  vendor: vendorLabel(oldest, locale),
                  minutes: formatCount(minutesSince(oldest.placedAt, now), locale),
                })
              : null
          }
          means={t('admin.plain.orders.means')}
        />
        <h3 className={styles.subTitle}>{t('admin.plain.orders.byStatus')}</h3>
        <BarList
          items={bars}
          formatValue={(value) => formatCount(value, locale)}
          emptyLabel={t('admin.plain.orders.leadEmpty')}
        />
      </InsightCard>

      <div className={styles.filters} role="group" aria-label={t('admin.orders.filterLabel')}>
        {filters.map((filter) => (
          <Button
            key={filter.code ?? 'all'}
            variant={state.statusCode === filter.code ? 'primary' : 'secondary'}
            aria-pressed={state.statusCode === filter.code}
            onClick={() => state.selectStatus(filter.code)}
          >
            {t(filter.labelKey)}
          </Button>
        ))}
      </div>

      <OrdersSearchBar state={state} />

      {state.reversed ? (
        <p className={styles.note} role="alert">
          {t('admin.ordersearch.reversed')}
        </p>
      ) : state.status === 'loading' ? (
        <p className={styles.note}>{t('common.loading')}</p>
      ) : state.rows.length === 0 ? (
        <EmptyState
          title={state.searching ? t('admin.ordersearch.noMatch') : t('admin.orders.empty')}
          hint={state.searching ? t('admin.ordersearch.noMatchHint') : t('admin.orders.emptyHint')}
        />
      ) : (
        <>
          <ul className={styles.list}>
            {state.rows.map((row) => (
              <li key={row.id}>
                <OrderCard row={row} steps={state.steps} now={now} actions={state.actions} />
              </li>
            ))}
          </ul>
          {state.hasMore ? (
            <Button variant="secondary" onClick={state.loadMore} disabled={state.loadingMore}>
              {t('admin.orders.loadMore')}
            </Button>
          ) : (
            <p className={styles.note}>{t('admin.orders.allShown')}</p>
          )}
        </>
      )}
    </div>
  );
}
