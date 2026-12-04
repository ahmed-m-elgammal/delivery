'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { hasNext, hasPrevious, pageEnd, pageStart } from '../../domain/customers';
import type { AdminCustomersState } from '../useAdminCustomers';
import { CustomerRow } from './CustomerRow';
import styles from './customers.module.css';

export function CustomersView({ state }: { state: AdminCustomersState }) {
  const { t, locale } = useI18n();
  const page = state.page;

  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.customers.error')} hint={t('admin.customers.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }
  if (!page) {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }

  const filtered = state.search !== '' || state.flaggedOnly;
  return (
    <div className={styles.page}>
      <p className={styles.note}>
        {t('admin.customers.subtitle', {
          count: formatCount(page.flagAt, locale),
          days: formatCount(page.windowDays, locale),
        })}
      </p>

      <form
        className={styles.toolbar}
        onSubmit={(event) => {
          event.preventDefault();
          state.submitSearch();
        }}
      >
        <div className={styles.search}>
          <TextField
            label={t('admin.customers.search')}
            placeholder={t('admin.customers.searchHint')}
            value={state.draft}
            onChange={(event) => state.setDraft(event.target.value)}
          />
        </div>
        <Button type="submit" variant="secondary">
          {t('admin.customers.searchSubmit')}
        </Button>
        <Button
          variant={state.flaggedOnly ? 'primary' : 'secondary'}
          aria-pressed={state.flaggedOnly}
          onClick={() => state.setFlaggedOnly(!state.flaggedOnly)}
        >
          {t('admin.customers.flaggedOnly')}
        </Button>
      </form>

      {page.rows.length === 0 ? (
        filtered ? (
          <EmptyState title={t('admin.customers.noMatch')} hint={t('admin.customers.noMatchHint')} />
        ) : (
          <EmptyState title={t('admin.customers.empty')} hint={t('admin.customers.emptyHint')} />
        )
      ) : (
        <>
          <ul className={styles.list} aria-busy={state.status === 'loading'}>
            {page.rows.map((customer) => (
              <CustomerRow key={customer.id} customer={customer} flagAt={page.flagAt} />
            ))}
          </ul>
          <div className={styles.pager}>
            <span className={styles.note}>
              {t('admin.customers.range', {
                from: formatCount(pageStart(page), locale),
                to: formatCount(pageEnd(page), locale),
                total: formatCount(page.total, locale),
              })}
            </span>
            <Button variant="secondary" disabled={!hasPrevious(page)} onClick={state.previous}>
              {t('admin.customers.previous')}
            </Button>
            <Button variant="secondary" disabled={!hasNext(page)} onClick={state.next}>
              {t('admin.customers.next')}
            </Button>
          </div>
        </>
      )}
    </div>
  );
}
