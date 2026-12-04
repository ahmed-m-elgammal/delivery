'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { MAX_QUERY_LENGTH } from '../../domain/orders-search';
import type { AdminOrdersState } from '../useAdminOrders';
import styles from './orders-list.module.css';

const KINDS = [null, 'delivery', 'pickup'] as const;

/** Text, period and kind filters above the status buttons. */
export function OrdersSearchBar({ state }: { state: AdminOrdersState }) {
  const { t } = useI18n();
  const { search } = state;
  return (
    <div className={styles.searchBar}>
      <TextField
        label={t('admin.ordersearch.query')}
        type="search"
        value={search.query}
        maxLength={MAX_QUERY_LENGTH}
        placeholder={t('admin.ordersearch.queryHint')}
        onChange={(event) => state.setSearch({ query: event.target.value })}
      />
      <TextField
        label={t('admin.ordersearch.from')}
        type="date"
        value={search.from}
        max={search.to || undefined}
        onChange={(event) => state.setSearch({ from: event.target.value })}
      />
      <TextField
        label={t('admin.ordersearch.to')}
        type="date"
        value={search.to}
        min={search.from || undefined}
        onChange={(event) => state.setSearch({ to: event.target.value })}
      />
      <div className={styles.filters} role="group" aria-label={t('admin.ordersearch.kind')}>
        {KINDS.map((kind) => (
          <Button
            key={kind ?? 'all'}
            variant={search.fulfilment === kind ? 'primary' : 'secondary'}
            aria-pressed={search.fulfilment === kind}
            onClick={() => state.setSearch({ fulfilment: kind })}
          >
            {t(`admin.ordersearch.kind.${kind ?? 'all'}`)}
          </Button>
        ))}
      </div>
      {state.searching ? (
        <Button variant="ghost" onClick={state.clearSearch}>
          {t('admin.ordersearch.clear')}
        </Button>
      ) : null}
    </div>
  );
}
