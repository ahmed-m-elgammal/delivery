'use client';

// The queue's toolbar: the search, the kind filters, and one chip per store.
//
// The store chips are not decoration. The queue is one list for every shop,
// oldest first, drawn a page at a time, so a store that has just queued
// thousands of rows sits at the bottom and is never drawn. Narrowing to that
// shop is how its rows are reached at all - and select-all then means that
// shop's rows on screen, which is the only reading of it that cannot approve a
// row nobody looked at.
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { APPROVAL_FILTERS, type ApprovalFilter } from '../approval-rows';
import styles from './approvals.module.css';

export interface StoreChip {
  id: string;
  name: string;
  count: number;
}

export interface ApprovalsToolbarProps {
  query: string;
  onQuery: (value: string) => void;
  filter: ApprovalFilter;
  onFilter: (filter: ApprovalFilter) => void;
  /** The store the queue is narrowed to, or null for all of them. */
  store: string | null;
  onStore: (store: string | null) => void;
  stores: StoreChip[];
  counts: Record<ApprovalFilter, number>;
  /** True when anything is narrowing the list, so the clear control is offered. */
  narrowed: boolean;
  onClear: () => void;
}

export function ApprovalsToolbar({
  query,
  onQuery,
  filter,
  onFilter,
  store,
  onStore,
  stores,
  counts,
  narrowed,
  onClear,
}: ApprovalsToolbarProps) {
  const { t, locale } = useI18n();
  const count = (value: number) => formatCount(value, locale);
  return (
    <div className={layout.toolbar}>
      <div className={layout.toolbarSearch}>
        <TextField
          label={t('approvals.searchLabel')}
          type="search"
          value={query}
          onChange={(event) => onQuery(event.target.value)}
        />
      </div>
      <div className={layout.toolbarFilters} role="group" aria-label={t('approvals.filterLabel')}>
        {APPROVAL_FILTERS.map((entry) => (
          <Button key={entry} variant="quiet" aria-pressed={filter === entry} onClick={() => onFilter(entry)}>
            <span className={styles.filterLabel}>
              <span>{t(`approvals.filter.${entry}`)}</span>
              <span className={styles.filterCount}>{count(counts[entry])}</span>
            </span>
          </Button>
        ))}
      </div>
      {stores.length > 1 ? (
        <div className={styles.storeFilter} role="group" aria-label={t('approvals.storeFilter')}>
          <Button variant="quiet" aria-pressed={store === null} onClick={() => onStore(null)}>
            {t('approvals.storeAll')}
          </Button>
          {stores.map((entry) => (
            <Button
              key={entry.id}
              variant="quiet"
              aria-pressed={store === entry.id}
              onClick={() => onStore(entry.id)}
            >
              <span className={styles.filterLabel}>
                <span>{entry.name}</span>
                <span className={styles.filterCount}>{count(entry.count)}</span>
              </span>
            </Button>
          ))}
        </div>
      ) : null}
      {narrowed ? (
        <div className={layout.toolbarEnd}>
          <Button variant="secondary" onClick={onClear}>
            {t('approvals.noMatch.clear')}
          </Button>
        </div>
      ) : null}
    </div>
  );
}
