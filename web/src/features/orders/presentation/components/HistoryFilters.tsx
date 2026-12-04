'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { HistoryKindFilter, HistoryStatusFilter } from '../../domain/history-filter';
import type { OrderHistoryState } from '../useOrderHistory';
import styles from './history.module.css';

const STATUSES: HistoryStatusFilter[] = ['all', 'open', 'done', 'lost'];
const KINDS: HistoryKindFilter[] = ['all', 'delivery', 'pickup'];

export function HistoryFilters({ state }: { state: OrderHistoryState }) {
  const { t, locale } = useI18n();
  const { filter } = state;
  return (
    <div className={styles.filters}>
      <input
        className={styles.search}
        type="search"
        value={filter.query}
        placeholder={t('history.search.placeholder')}
        aria-label={t('history.search.label')}
        onChange={(event) => state.setFilter({ query: event.target.value })}
      />
      <div className={styles.chips} role="group" aria-label={t('history.filter.period')}>
        {(['day', 'week'] as const).map((period) => (
          <Button
            key={period}
            variant={state.period === period ? 'primary' : 'secondary'}
            aria-pressed={state.period === period}
            onClick={() => state.setPeriod(period)}
          >
            {t(`history.period.${period}`)}
          </Button>
        ))}
      </div>
      <div className={styles.chips} role="group" aria-label={t('history.filter.status')}>
        {STATUSES.map((status) => (
          <Button
            key={status}
            variant={filter.status === status ? 'primary' : 'secondary'}
            aria-pressed={filter.status === status}
            onClick={() => state.setFilter({ status })}
          >
            {t(`history.status.${status}`)}
          </Button>
        ))}
      </div>
      <div className={styles.chips} role="group" aria-label={t('history.filter.kind')}>
        {KINDS.map((kind) => (
          <Button
            key={kind}
            variant={filter.kind === kind ? 'primary' : 'secondary'}
            aria-pressed={filter.kind === kind}
            onClick={() => state.setFilter({ kind })}
          >
            {t(`history.kind.${kind}`)}
          </Button>
        ))}
      </div>
      {state.data ? (
        <span className={styles.matchCount}>
          {t('history.matches', {
            shown: formatCount(state.rows.length, locale),
            total: formatCount(state.data.rows.length, locale),
          })}
        </span>
      ) : null}
    </div>
  );
}
