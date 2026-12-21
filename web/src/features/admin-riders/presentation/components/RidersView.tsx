'use client';

// Admin riders: the queue of people who asked for driver mode, the riders who
// hold cash for Marketak, and the vendor each approved rider is tied to. One
// table, and the form to make a rider lives in a sheet so the queue never moves
// under the admin's cursor.
import { useRef, useState } from 'react';
import { BarList } from '@/components/charts/BarList';
import { InsightCard } from '@/components/insight/Insight';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconPlus, IconRefresh, IconTruck } from '@/components/ui/icons';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import {
  Table,
  TableBody,
  TableHeaderCell,
  TableHead,
  TableRow,
} from '@/components/ui/Table';
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatMoney } from '@/lib/format';
import type { SettlementAccount } from '../../../admin-settlements/domain/settlements';
import { RIDER_FILTERS } from '../../domain/riders';
import { accountsOwing, stoppedRiders } from '../plain-riders';
import type { AdminRidersState } from '../useAdminRiders';
import { useRoleCodes } from '../useRoleCodes';
import { RiderForm } from './RiderForm';
import { RoleCodesCard } from './RoleCodesCard';
import { RiderTableRow } from './RiderTableRow';
import styles from './riders.module.css';

export function RidersView({ state }: { state: AdminRidersState }) {
  const { t, locale } = useI18n();
  const [creating, setCreating] = useState(false);
  const addButton = useRef<HTMLButtonElement>(null);
  // the codes that let a rider in without an approval step (0204)
  const codes = useRoleCodes();

  const closePanel = () => {
    setCreating(false);
    addButton.current?.focus();
  };

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={1} />
        <Skeleton lines={5} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          icon={<IconTruck size="md" />}
          title={t('admin.riders.error')}
          hint={t('admin.riders.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const count = (value: number) => formatCount(value, locale);
  const money = (piasters: number) => formatMoney(piasters, locale, t('common.egp'));
  // The ranked list comes from the settlement accounts, the same rows the cash
  // screen settles, so these bars add up to the tile above them and name
  // everyone who holds Marketak's cash, not only the people in the queue.
  const nameOf = (account: SettlementAccount) =>
    (locale === 'ar' ? account.nameAr : account.nameEn) || account.accountId;
  const owing = accountsOwing(state.cashAccounts, nameOf);
  const empty = state.counts.all === 0;

  const addButtonEl = (
    <Button ref={addButton} variant="primary" onClick={() => setCreating(true)} aria-expanded={creating}>
      <IconPlus size="sm" />
      {t('admin.riders.add')}
    </Button>
  );

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}

      {empty ? null : (
        <StatRow columns={4}>
          <StatTile
            label={t('admin.riders.tileOwed')}
            value={money(state.holding)}
            hint={t('admin.riders.tileOwedHint')}
            tone="lead"
          />
          <StatTile
            label={t('admin.plain.riders.tileRequested')}
            value={count(state.counts.requested)}
            hint={t('admin.plain.riders.tileRequestedHint')}
            tone={state.counts.requested > 0 ? 'alert' : 'default'}
          />
          <StatTile
            label={t('admin.plain.riders.tileApproved')}
            value={count(state.counts.approved)}
            hint={t('admin.plain.riders.tileApprovedHint')}
          />
          <StatTile
            label={t('admin.plain.riders.tileStopped')}
            value={count(stoppedRiders(state.counts))}
            hint={t('admin.plain.riders.tileStoppedHint')}
          />
        </StatRow>
      )}

      {empty ? null : (
        <InsightCard title={t('admin.plain.riders.oweTitle')} meta={t('admin.riders.topMeta')}>
          <BarList items={owing} formatValue={money} emptyLabel={t('admin.plain.riders.oweEmpty')} />
        </InsightCard>
      )}

      <section className={styles.listSection}>
        <div className={layout.toolbar}>
          <div className={layout.toolbarSearch}>
            <TextField
              label={t('admin.riders.search')}
              placeholder={t('admin.riders.searchHint')}
              type="search"
              value={state.query}
              onChange={(event) => state.setQuery(event.target.value)}
            />
          </div>
          <div className={layout.toolbarFilters} role="group" aria-label={t('admin.riders.filterLabel')}>
            {RIDER_FILTERS.map((filter) => (
              <Button
                key={filter}
                variant="quiet"
                aria-pressed={state.filter === filter}
                onClick={() => state.setFilter(filter)}
              >
                <span className={styles.filterLabel}>
                  <span>{t(`admin.riders.filter.${filter}`)}</span>
                  {empty ? null : <span className={styles.count}>{count(state.counts[filter])}</span>}
                </span>
              </Button>
            ))}
          </div>
          <div className={layout.toolbarEnd}>
            <Button variant="secondary" onClick={state.reload}>
              <IconRefresh size="sm" />
              {t('common.refresh')}
            </Button>
            {addButtonEl}
          </div>
        </div>

        {state.error ? (
          <p className={styles.error} role="alert">
            {t(`admin.riders.error.${state.error}`)}
          </p>
        ) : null}

        {empty ? (
          <EmptyState
            icon={<IconTruck size="md" />}
            title={t('admin.riders.empty')}
            hint={t('admin.riders.emptyHint')}
            action={
              <Button variant="secondary" onClick={() => setCreating(true)}>
                {t('admin.riders.emptyAction')}
              </Button>
            }
          />
        ) : state.visible.length === 0 ? (
          <EmptyState
            icon={<IconTruck size="md" />}
            title={t('admin.riders.noMatch')}
            hint={t('admin.riders.noMatchHint')}
            action={
              <Button
                variant="secondary"
                onClick={() => {
                  state.setQuery('');
                  state.setFilter('all');
                }}
              >
                {t('admin.riders.noMatchClear')}
              </Button>
            }
          />
        ) : (
          <Table plain label={t('admin.riders.title')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.riders.colRider')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.riders.colState')}</TableHeaderCell>
                <TableHeaderCell numeric>{t('admin.riders.colOwes')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.riders.colVendor')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.riders.colDecision')}</TableHeaderCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {state.visible.map((rider) => (
                <RiderTableRow
                  key={rider.userId}
                  rider={rider}
                  vendors={state.vendors}
                  busy={state.busyId === rider.userId || state.creating}
                  onDecide={state.decide}
                  onLink={state.link}
                />
              ))}
            </TableBody>
          </Table>
        )}
      </section>

      <RoleCodesCard state={codes} />

      {creating ? (
        <Sheet
          title={t('admin.riders.add')}
          description={t('admin.riders.create.emailHint')}
          onClose={closePanel}
        >
          <RiderForm
            vendors={state.vendors}
            busy={state.creating}
            onCreate={state.create}
            stoppedFor={state.stoppedFor}
            onClose={closePanel}
          />
        </Sheet>
      ) : null}
    </div>
  );
}
