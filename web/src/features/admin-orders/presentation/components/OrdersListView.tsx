'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatClock, formatDate } from '@/lib/format';
import { vendorLabel } from '../../domain/orders';
import type { AdminOrdersState } from '../useAdminOrders';
import styles from './orders-list.module.css';

export function OrdersListView({ state }: { state: AdminOrdersState }) {
  const { t, locale } = useI18n();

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

  const stepOf = (code: string) => state.steps.find((step) => step.code === code);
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

      {state.status === 'loading' ? (
        <p className={styles.note}>{t('common.loading')}</p>
      ) : state.rows.length === 0 ? (
        <EmptyState title={t('admin.orders.empty')} hint={t('admin.orders.emptyHint')} />
      ) : (
        <>
          <ul className={styles.list}>
            {state.rows.map((row) => {
              const step = stepOf(row.statusCode);
              return (
                <li key={row.id} className={styles.row}>
                  <div className={styles.identity}>
                    <span className={styles.code} dir="ltr">
                      {row.code}
                    </span>
                    <span className={styles.meta}>{vendorLabel(row, locale)}</span>
                  </div>
                  <div className={styles.pills}>
                    <Pill tone={step?.tone ?? 'neutral'}>{step ? t(step.labelKey) : row.statusCode}</Pill>
                    {row.fulfilment === 'pickup' ? (
                      <Pill tone="neutral">{t('admin.orders.pickup')}</Pill>
                    ) : null}
                    {row.needsConfirmationCall ? (
                      <Pill tone="warning">{t('admin.orders.callNeeded')}</Pill>
                    ) : null}
                  </div>
                  <div className={styles.when}>
                    <span>{formatClock(row.placedAt, locale)}</span>
                    <span className={styles.meta}>{formatDate(row.placedAt.slice(0, 10), locale)}</span>
                  </div>
                  <span className={styles.total}>
                    <PriceLabel piasters={row.totalPiasters} />
                  </span>
                </li>
              );
            })}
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
