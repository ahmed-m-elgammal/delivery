'use client';

import { BarList } from '@/components/charts/BarList';
import { InsightCard, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { LinkButton } from '@/components/ui/LinkButton';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount, formatPlural } from '@/lib/format';
import { hasNext, hasPrevious, pageEnd, pageStart } from '../../domain/customers';
import { customersLead, topRefusers } from '../plain-customers';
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
  const count = (value: number) => formatCount(value, locale);
  const flaggedHere = page.rows.filter((row) => row.flagged).length;
  const blockedHere = page.rows.filter((row) => row.isBlocked).length;
  const lead = customersLead(page, { count });
  const top = topRefusers(page.rows, (row) => row.name || row.email || row.id);
  // Nothing on the page means nothing to count: the card carries the sentence
  // and stops there, rather than printing three zeroes to prove it.
  const empty = page.rows.length === 0;
  const refusedLabel = formatPlural(page.flagAt, locale, t, {
    one: 'admin.customers.refusedOrderOne',
    two: 'admin.customers.refusedOrderTwo',
    few: 'admin.customers.refusedOrderFew',
    many: 'admin.customers.refusedOrderMany',
  });

  return (
    <div className={styles.page}>
      <p className={styles.note}>
        {t('admin.customers.subtitle', {
          // English says {n}, Arabic says {refusedOrder}; both names carry the
          // same label so neither language can render a raw placeholder.
          n: refusedLabel,
          refusedOrder: refusedLabel,
          day: formatPlural(page.windowDays, locale, t, {
            one: 'admin.customers.dayOne',
            two: 'admin.customers.dayTwo',
            few: 'admin.customers.dayFew',
            many: 'admin.customers.dayMany',
          }),
        })}
      </p>

      <InsightCard title={t('admin.plain.customers.summaryTitle')}>
        <InsightLead lead={t(lead.key, lead.vars)} means={t('admin.plain.customers.means')} />
        {empty ? null : (
          <>
            <InsightTiles>
              <InsightTile
                label={t('admin.plain.customers.tileTotal')}
                value={count(page.total)}
                hint={t('admin.plain.customers.tileTotalHint')}
              />
              <InsightTile
                label={t('admin.plain.customers.tileFlagged')}
                value={count(flaggedHere)}
                hint={t('admin.plain.customers.tileFlaggedHint', {
                  refusedOrder: formatPlural(page.flagAt, locale, t, {
                    one: 'admin.customers.refusedOrderOne',
                    two: 'admin.customers.refusedOrderTwo',
                    few: 'admin.customers.refusedOrderFew',
                    many: 'admin.customers.refusedOrderMany',
                  }),
                  day: formatPlural(page.windowDays, locale, t, {
                    one: 'admin.customers.dayOne',
                    two: 'admin.customers.dayTwo',
                    few: 'admin.customers.dayFew',
                    many: 'admin.customers.dayMany',
                  }),
                })}
              />
              <InsightTile
                label={t('admin.plain.customers.tileBlocked')}
                value={count(blockedHere)}
                hint={t('admin.plain.customers.tileBlockedHint')}
              />
            </InsightTiles>
            <h3 className={styles.subTitle}>{t('admin.plain.customers.topTitle')}</h3>
            <BarList items={top} formatValue={count} emptyLabel={t('admin.plain.customers.topEmpty')} />
          </>
        )}
      </InsightCard>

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
          <EmptyState
            title={t('admin.customers.empty')}
            hint={t('admin.customers.emptyHint')}
            action={
              <LinkButton href="/admin/orders/">{t('admin.customers.emptyAction')}</LinkButton>
            }
          />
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
