'use client';

import { FilterBar } from '@/components/ui/FilterBar';
import { useI18n } from '@/i18n';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { formatCount } from '@/lib/format';
import type { HistoryKindFilter, HistoryStatusFilter } from '../../domain/history-filter';
import type { OrderHistoryState } from '../useOrderHistory';
import styles from './history.module.css';

const STATUSES: HistoryStatusFilter[] = ['all', 'open', 'done', 'lost'];
const KINDS: HistoryKindFilter[] = ['all', 'delivery', 'pickup'];

/**
 * The day's filters in one bar: the search, the period and the order state
 * stay in view; delivery or pickup waits behind "more filters".
 */
export function HistoryFilters({ state }: { state: OrderHistoryState }) {
  const { t, locale } = useI18n();
  const { filter } = state;
  const periodChips = (['day', 'week'] as const).map((period) => ({
    key: `period-${period}`,
    label: t(`history.period.${period}`),
    active: state.period === period,
    onSelect: () => state.setPeriod(period),
  }));
  const statusChips = STATUSES.map((status) => ({
    key: `status-${status}`,
    label: t(`history.status.${status}`),
    active: filter.status === status,
    counts: status !== 'all',
    onSelect: () => state.setFilter({ status }),
  }));
  const kindChips = KINDS.map((kind) => ({
    key: `kind-${kind}`,
    label: t(`history.kind.${kind}`),
    active: filter.kind === kind,
    counts: kind !== 'all',
    onSelect: () => state.setFilter({ kind }),
  }));

  return (
    <FilterBar
      search={{
        label: t('history.search.label'),
        placeholder: t('history.search.placeholder'),
        value: filter.query,
        onChange: (query) => state.setFilter({ query }),
      }}
      primary={[...periodChips, ...statusChips]}
      primaryLabel={t('filters.group')}
      secondary={kindChips}
      secondaryLabel={t('history.filter.kind')}
      trailing={
        state.data ? (
          <span className={styles.matchCount}>
            {t('history.matches', {
              shown: countNoun(t, locale, state.rows.length, 'order'),
              total: countNoun(t, locale, state.data.rows.length, 'order'),
            })}
          </span>
        ) : null
      }
    />
  );
}
