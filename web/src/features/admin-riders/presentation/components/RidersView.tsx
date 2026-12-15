'use client';

import { BarList } from '@/components/charts/BarList';
import { InsightCard, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount, formatMoney } from '@/lib/format';
import { RIDER_FILTERS } from '../../domain/riders';
import { riderHintKey, ridersLead, ridersOwing, stoppedRiders } from '../plain-riders';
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

  /** The form is on this screen, so the empty state takes them to it. */
  const focusRiderForm = () => {
    const field = document.querySelector<HTMLInputElement>('input[name="rider-email"]');
    field?.scrollIntoView({ block: 'center', behavior: 'smooth' });
    field?.focus({ preventScroll: true });
  };

  const count = (value: number) => formatCount(value, locale);
  const nameOf = (rider: (typeof state.visible)[number]) => rider.name || rider.email || rider.userId;
  const lead = ridersLead(state.counts, {
    count,
    plural: (value) => new Intl.PluralRules(locale).select(value),
  });
  const owing = ridersOwing(state.visible, nameOf);
  const stopped = stoppedRiders(state.counts);
  // Nothing to count means no tiles and no ranking, only the sentence.
  const empty = state.counts.all === 0;

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.riders.subtitle')}</p>

      <InsightCard title={t('admin.plain.riders.summaryTitle')}>
        <InsightLead lead={t(lead.key, lead.vars)} means={t('admin.plain.riders.means')} />
        {empty ? null : (
          <>
            <InsightTiles>
              <InsightTile
                label={t('admin.plain.riders.tileApproved')}
                value={count(state.counts.approved)}
                hint={t('admin.plain.riders.tileApprovedHint')}
              />
              <InsightTile
                label={t('admin.plain.riders.tileRequested')}
                value={count(state.counts.requested)}
                hint={t('admin.plain.riders.tileRequestedHint')}
              />
              <InsightTile
                label={t('admin.plain.riders.tileStopped')}
                value={count(stopped)}
                hint={t('admin.plain.riders.tileStoppedHint')}
              />
            </InsightTiles>
            <h3 className={styles.subTitle}>{t('admin.plain.riders.oweTitle')}</h3>
            <BarList
              items={owing}
              formatValue={(value) => formatMoney(value, locale, t('common.egp'))}
              emptyLabel={t('admin.plain.riders.oweEmpty')}
            />
          </>
        )}
      </InsightCard>

      <RiderForm
        vendors={state.vendors}
        busy={state.creating}
        onCreate={state.create}
        stoppedFor={state.stoppedFor}
      />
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
                {/* A page with no riders carries no counts on its chips; a page
                    with any carries all of them, zeros included. */}
                {empty ? null : (
                  <span className={styles.count}>{formatCount(state.counts[filter], locale)}</span>
                )}
              </span>
            </Button>
          ))}
        </div>
      </div>

      {state.counts.all === 0 ? (
        <EmptyState
          title={t('admin.riders.empty')}
          hint={t('admin.riders.emptyHint')}
          action={
            <Button variant="secondary" onClick={focusRiderForm}>
              {t('admin.riders.emptyAction')}
            </Button>
          }
        />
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
