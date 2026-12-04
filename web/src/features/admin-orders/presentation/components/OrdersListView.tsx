'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { useNow } from '@/features/orders/presentation/useNow';
import type { AdminOrdersState } from '../useAdminOrders';
import { OrdersSearchBar } from './OrdersSearchBar';
import { OrderCard } from './OrderCard';
import styles from './orders-list.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

export function OrdersListView({ state }: { state: AdminOrdersState }) {
  const { t } = useI18n();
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

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.orders.subtitle')}</p>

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
