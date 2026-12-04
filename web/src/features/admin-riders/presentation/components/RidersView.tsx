'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { RIDER_FILTERS } from '../../domain/riders';
import type { AdminRidersState } from '../useAdminRiders';
import { RiderForm } from './RiderForm';
import { RiderRow } from './RiderRow';
import styles from './riders.module.css';

export function RidersView({ state }: { state: AdminRidersState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.riders.error')} hint={t('admin.riders.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.riders.subtitle')}</p>
      <RiderForm vendors={state.vendors} busy={state.creating} onCreate={state.create} />
      {state.error ? (
        <p className={styles.error} role="alert">
          {t(`admin.riders.error.${state.error}`)}
        </p>
      ) : null}

      <div className={styles.toolbar}>
        <div className={styles.search}>
          <TextField
            label={t('admin.riders.search')}
            placeholder={t('admin.riders.searchHint')}
            value={state.query}
            onChange={(event) => state.setQuery(event.target.value)}
          />
        </div>
        <div className={styles.filters} role="group" aria-label={t('admin.riders.filterLabel')}>
          {RIDER_FILTERS.map((filter) => (
            <Button
              key={filter}
              variant={state.filter === filter ? 'primary' : 'secondary'}
              aria-pressed={state.filter === filter}
              onClick={() => state.setFilter(filter)}
            >
              <span className={styles.filterLabel}>
                <span>{t(`admin.riders.filter.${filter}`)}</span>
                <span className={styles.count}>{formatCount(state.counts[filter], locale)}</span>
              </span>
            </Button>
          ))}
        </div>
      </div>

      {state.counts.all === 0 ? (
        <EmptyState title={t('admin.riders.empty')} hint={t('admin.riders.emptyHint')} />
      ) : state.visible.length === 0 ? (
        <EmptyState title={t('admin.riders.noMatch')} hint={t('admin.riders.noMatchHint')} />
      ) : (
        <ul className={styles.list}>
          {state.visible.map((rider) => (
            <RiderRow
              key={rider.userId}
              rider={rider}
              vendors={state.vendors}
              busy={state.busyId === rider.userId}
              onDecide={state.decide}
              onLink={state.link}
            />
          ))}
        </ul>
      )}
    </div>
  );
}
