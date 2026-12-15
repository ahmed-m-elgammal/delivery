'use client';

import { InsightCard } from '@/components/insight/Insight';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconReceipt } from '@/components/ui/icons';
import { LinkButton } from '@/components/ui/LinkButton';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, minutesSince } from '@/lib/format';
import { useNow } from '@/features/orders/presentation/useNow';
import { vendorLabel } from '../../domain/orders';
import { oldestOpen, statusCounts } from '../plain-orders';
import { listComma, stepClause } from '../../../admin-ops/domain/counts-copy';
import type { AdminOrdersState } from '../useAdminOrders';
import { OrdersFilterBar } from './OrdersFilterBar';
import { OrderCard } from './OrderCard';
import styles from './orders-list.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

export function OrdersListView({ state }: { state: AdminOrdersState }) {
  const { t, locale } = useI18n();
  const now = useNow(CLOCK_TICK_MS);

  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t('admin.orders.error')}
          hint={t('admin.orders.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const counts = statusCounts(state.rows, state.steps);
  const parts = counts.map((row) => stepClause(t, locale, row.count, row.code)).join(listComma(locale));
  const bars = counts.map((row) => ({ id: row.code, label: t(row.labelKey), value: row.count }));
  const oldest = oldestOpen(state.rows, state.steps);
  /** Nothing filtered and nothing found means the account has no orders yet,
   *  which is not the admin's filter to fix. */
  const noOrdersYet = !state.searching && state.statusCode === null;
  /** A search or a status filter that found nothing: the way out is to clear it. */
  const filteredEmpty = !noOrdersYet;
  const clearFilters = () => {
    state.clearSearch();
    state.selectStatus(null);
  };
  /** The empty state offers the way out of a filter, so the bar does not repeat it. */
  const emptyStateShown = state.status === 'ready' && !state.reversed && state.rows.length === 0;

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}

      {emptyStateShown ? null : (
        <InsightCard
          title={t('admin.plain.orders.summaryTitle')}
          meta={
            oldest
              ? t('admin.plain.orders.oldest', {
                  code: oldest.code,
                  vendor: vendorLabel(oldest, locale),
                  minutes: formatCount(minutesSince(oldest.placedAt, now), locale),
                })
              : t(parts ? 'admin.plain.orders.lead' : 'admin.plain.orders.leadEmpty', { parts })
          }
        >
          {state.rows.length === 0 ? null : (
            <ul className={styles.countRows}>
              {bars.map((bar) => (
                <li key={bar.id} className={styles.countRow}>
                  <span className={styles.countLabel}>{bar.label}</span>
                  <span className={styles.countValue}>{formatCount(bar.value, locale)}</span>
                </li>
              ))}
            </ul>
          )}
        </InsightCard>
      )}

      <OrdersFilterBar state={state} hideClear={emptyStateShown} />

      {state.droppedStatus ? (
        <p className={styles.note} role="alert">
          {t('admin.ordersearch.droppedStatus')}
        </p>
      ) : null}
      {state.reversed ? (
        <p className={styles.note} role="alert">
          {t('admin.ordersearch.reversed')}
        </p>
      ) : state.status === 'loading' ? (
        <Skeleton lines={4} />
      ) : state.rows.length === 0 ? (
        <EmptyState
          icon={<IconReceipt size="md" />}
          title={state.searching ? t('admin.ordersearch.noMatch') : t('admin.orders.empty')}
          hint={
            state.searching
              ? t('admin.ordersearch.noMatchHint')
              : noOrdersYet
                ? t('admin.orders.emptyNewHint')
                : t('admin.orders.emptyHint')
          }
          action={
            filteredEmpty ? (
              <Button variant="secondary" onClick={clearFilters}>
                {t('admin.orders.clearFilters')}
              </Button>
            ) : (
              <LinkButton variant="secondary" href="/admin/board/">
                {t('admin.orders.emptyAction')}
              </LinkButton>
            )
          }
        />
      ) : (
        <>
          <ul className={styles.list}>
            {state.rows.map((row) => (
              <li key={row.id}>
                <OrderCard
                  row={row}
                  steps={state.steps}
                  now={now}
                  actions={state.actions}
                  late={state.lateByCode.get(row.code)}
                />
              </li>
            ))}
          </ul>
          {/* the page is five rows: say how many the filter matched, or the list
              reads as everything there is */}
          {state.total !== null && state.total > state.rows.length ? (
            <p className={styles.note}>
              {t('list.capped.of', { shown: state.rows.length, total: state.total })}
            </p>
          ) : null}
          {state.moreFailed ? (
            // the rows above are still current; only the next page is missing,
            // so the way out sits here rather than a banner over the whole list
            <p className={styles.note}>
              {t('admin.orders.loadMoreFailed')}{' '}
              <Button variant="ghost" onClick={state.loadMore}>
                {t('common.retry')}
              </Button>
            </p>
          ) : state.hasMore ? (
            <div className={styles.moreRow}>
              <Button variant="secondary" onClick={state.loadMore} disabled={state.loadingMore}>
                {t('admin.orders.loadMore')}
              </Button>
            </div>
          ) : (
            <p className={styles.note}>{t('admin.orders.allShown')}</p>
          )}
        </>
      )}
    </div>
  );
}
