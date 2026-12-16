'use client';

import { Button } from '@/components/ui/Button';
import { DateField } from '@/components/ui/DateField';
import { FilterBar } from '@/components/ui/FilterBar';
import { useI18n } from '@/i18n';
import { MAX_QUERY_LENGTH } from '../../domain/orders-search';
import type { AdminOrdersState } from '../useAdminOrders';

const KINDS = [null, 'delivery', 'pickup'] as const;

/**
 * The orders list filters in one bar: the text search and the status chips
 * stay in view; the day range and the delivery kind wait behind "more
 * filters", which counts what is on while it is folded away.
 */
export function OrdersFilterBar({
  state,
  hideClear = false,
}: {
  state: AdminOrdersState;
  /** The empty state already offers to clear the filters, so this bar keeps quiet. */
  hideClear?: boolean;
}) {
  const { t } = useI18n();
  const { search } = state;
  const statuses = [{ code: null, labelKey: 'admin.orders.allStatuses' }, ...state.steps];
  const statusChips = statuses.map((status) => ({
    key: status.code ?? 'all',
    label: t(status.labelKey),
    active: state.statusCode === status.code,
    onSelect: () => state.selectStatus(status.code),
  }));
  const kindChips = KINDS.map((kind) => ({
    key: kind ?? 'all',
    label: t(`admin.ordersearch.kind.${kind ?? 'all'}`),
    active: search.fulfilment === kind,
    // "delivery and pickup" is on whenever nothing is picked: not a hidden filter.
    counts: kind !== null,
    onSelect: () => state.setSearch({ fulfilment: kind }),
  }));
  const dayRange = search.from !== '' || search.to !== '';

  return (
    <FilterBar
      search={{
        label: t('admin.ordersearch.query'),
        placeholder: t('admin.ordersearch.queryHint'),
        value: search.query,
        maxLength: MAX_QUERY_LENGTH,
        onChange: (query) => state.setSearch({ query }),
      }}
      primary={statusChips}
      primaryLabel={t('admin.orders.filterLabel')}
      secondary={kindChips}
      secondaryLabel={t('admin.ordersearch.kind')}
      moreExtras={
        <>
          <DateField
            label={t('admin.ordersearch.from')}
            value={search.from}
            onChange={(from) => state.setSearch({ from })}
          />
          <DateField
            label={t('admin.ordersearch.to')}
            value={search.to}
            onChange={(to) => state.setSearch({ to })}
          />
        </>
      }
      extraFolded={dayRange}
      trailing={
        <>
          {/* 0201: the orders waiting on a confirmation call. The read takes no
              other filter, so turning it on clears them. */}
          <Button
            variant={state.held ? 'primary' : 'ghost'}
            aria-pressed={state.held}
            onClick={() => state.selectHeld(!state.held)}
          >
            {t('admin.ordersearch.held')}
          </Button>
          {!state.held && state.searching && !hideClear ? (
            <Button variant="ghost" onClick={state.clearSearch}>
              {t('admin.ordersearch.clear')}
            </Button>
          ) : null}
        </>
      }
    />
  );
}
