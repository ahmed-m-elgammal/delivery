'use client';

// Admin customers: who ordered, what came of it, and the refusals that flag
// them. One table rather than a stack of cards, because these rows are read
// down a column: the same figure, in the same place, for every customer.
import { BarList } from '@/components/charts/BarList';
import { InsightCard } from '@/components/insight/Insight';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconRefresh, IconUser } from '@/components/ui/icons';
import { LinkButton } from '@/components/ui/LinkButton';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { countNoun as countNounOf } from '../../../admin-ops/domain/counts-copy';
import { hasNext, hasPrevious, pageEnd, pageStart } from '../../domain/customers';
import { topRefusers } from '../plain-customers';
import type { AdminCustomersState } from '../useAdminCustomers';
import { CustomerTable } from './CustomerTable';
import styles from './customers.module.css';

export function CustomersView({ state }: { state: AdminCustomersState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={1} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }
  if (state.status === 'error' || !state.page) {
    return (
      <div className={layout.page}>
        <EmptyState
          icon={<IconUser size="md" />}
          title={t('admin.customers.error')}
          hint={t('admin.customers.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const page = state.page;
  const count = (value: number) => formatCount(value, locale);
  const countNoun = (value: number, kind: 'order' | 'lastDays') =>
    countNounOf(t, locale, value, kind);
  const filtered = state.search !== '' || state.flaggedOnly;
  const flaggedHere = page.rows.filter((row) => row.flagged).length;
  const blockedHere = page.rows.filter((row) => row.isBlocked).length;
  const refusalsHere = page.rows.reduce((total, row) => total + row.refusals, 0);
  const top = topRefusers(page.rows, (row) => row.name || row.email || row.id);
  const rows = page.rows;

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}

      <StatRow columns={4}>
        <StatTile
          label={t('admin.customers.refusals', { days: countNoun(page.windowDays, 'lastDays') })}
          value={count(refusalsHere)}
          hint={t('admin.customers.tileRefusalsHint')}
          tone="lead"
        />
        <StatTile
          label={t('admin.plain.customers.tileFlagged')}
          value={count(flaggedHere)}
          hint={t('admin.plain.customers.tileFlaggedHint', {
            countOrders: countNoun(page.flagAt, 'order'),
            days: countNoun(page.windowDays, 'lastDays'),
          })}
          tone={flaggedHere > 0 ? 'alert' : 'default'}
        />
        <StatTile
          label={t('admin.plain.customers.tileBlocked')}
          value={count(blockedHere)}
          hint={t('admin.plain.customers.tileBlockedHint')}
        />
        <StatTile
          label={t('admin.plain.customers.tileTotal')}
          value={count(page.total)}
          hint={t('admin.plain.customers.tileTotalHint')}
        />
      </StatRow>

      {rows.length === 0 ? null : (
        <InsightCard
          title={t('admin.plain.customers.topTitle')}
          meta={t('admin.customers.topMeta')}
        >
          <BarList items={top} formatValue={count} emptyLabel={t('admin.plain.customers.topEmpty')} />
        </InsightCard>
      )}

      <section className={styles.listSection}>
        <div className={layout.toolbar}>
          <form
            className={`${layout.toolbarSearch} ${styles.searchForm}`}
            onSubmit={(event) => {
              event.preventDefault();
              state.submitSearch();
            }}
          >
            <TextField
              label={t('admin.customers.search')}
              placeholder={t('admin.customers.searchHint')}
              type="search"
              value={state.draft}
              onChange={(event) => state.setDraft(event.target.value)}
            />
            <Button type="submit" variant="secondary">
              {t('admin.customers.searchSubmit')}
            </Button>
          </form>
          <div className={layout.toolbarFilters}>
            <Button
              variant="quiet"
              aria-pressed={state.flaggedOnly}
              onClick={() => state.setFlaggedOnly(!state.flaggedOnly)}
            >
              <span className={styles.filterLabel}>
                <span>{t('admin.customers.flaggedOnly')}</span>
                <span className={styles.count}>{count(flaggedHere)}</span>
              </span>
            </Button>
          </div>
          <div className={layout.toolbarEnd}>
            <Button variant="secondary" onClick={state.reload}>
              <IconRefresh size="sm" />
              {t('common.refresh')}
            </Button>
          </div>
        </div>

        {rows.length === 0 ? (
          filtered ? (
            <EmptyState
              icon={<IconUser size="md" />}
              title={t('admin.customers.noMatch')}
              hint={t('admin.customers.noMatchHint')}
              action={
                <Button variant="secondary" onClick={state.clearSearch}>
                  {t('admin.customers.noMatchClear')}
                </Button>
              }
            />
          ) : (
            <EmptyState
              icon={<IconUser size="md" />}
              title={t('admin.customers.empty')}
              hint={t('admin.customers.emptyHint')}
              action={<LinkButton href="/admin/orders/">{t('admin.customers.emptyAction')}</LinkButton>}
            />
          )
        ) : (
          <CustomerTable rows={rows} windowDays={page.windowDays} />
        )}

        {rows.length === 0 ? null : (
          <div className={styles.pager}>
            <span className={styles.note}>
              {t('admin.customers.range', {
                from: count(pageStart(page)),
                to: count(pageEnd(page)),
                total: count(page.total),
              })}
            </span>
            <Button variant="secondary" disabled={!hasPrevious(page)} onClick={state.previous}>
              {t('admin.customers.previous')}
            </Button>
            <Button variant="secondary" disabled={!hasNext(page)} onClick={state.next}>
              {t('admin.customers.next')}
            </Button>
          </div>
        )}
      </section>
    </div>
  );
}
