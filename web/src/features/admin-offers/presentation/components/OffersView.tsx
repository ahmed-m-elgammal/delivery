'use client';

// The offers popup on the shared layer: what is showing, what is waiting for its
// dates and what has ended, then one table of offers. Writing an offer happens in
// a side sheet, so the list never moves under the cursor while it is typed.
import { useMemo, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { RowAction } from '@/components/ui/RowAction';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatDay } from '@/lib/format';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { offerState, type Offer } from '../../domain/offers';
import { OFFER_FILTERS, countStates, filterOffers, type OfferFilter } from '../offer-rows';
import type { AdminOffersState } from '../useAdminOffers';
import { OfferForm } from './OfferForm';
import styles from './offers.module.css';

export function OffersView({ state }: { state: AdminOffersState }) {
  const { t, locale } = useI18n();
  const [filter, setFilter] = useState<OfferFilter>('all');
  const counts = useMemo(() => countStates(state.offers, state.nowMs), [state.offers, state.nowMs]);
  const shown = filterOffers(state.offers, filter, state.nowMs);
  const count = (value: number) => formatCount(value, locale);

  if (state.status === 'loading') {
    return (
      <div className={`${layout.page} ${styles.host}`}>
        <Skeleton lines={1} />
        <Skeleton lines={5} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={`${layout.page} ${styles.host}`}>
        <EmptyState
          title={t('offers.loadError')}
          hint={t('offers.loadErrorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const row = (offer: Offer) => {
    const current = offerState(offer, state.nowMs);
    const first = cairoDayIso(new Date(offer.startsAt).getTime());
    const last = cairoDayIso(new Date(offer.endsAt).getTime() - 1);
    return (
      <TableRow key={offer.id}>
        <TableCell wrap>
          <span className={styles.identity}>
            <span className={styles.name}>
              <bdi>{locale === 'ar' ? offer.titleAr : offer.titleEn}</bdi>
            </span>
            {offer.promoCode ? (
              <span className={styles.meta} dir="ltr">
                {offer.promoCode}
              </span>
            ) : null}
          </span>
        </TableCell>
        <TableCell muted>
          {t('offers.range', { from: formatDay(first, locale), to: formatDay(last, locale) })}
        </TableCell>
        <TableCell>
          <span className={styles.state} data-state={current}>
            {t(`offers.state.${current}`)}
          </span>
        </TableCell>
        <TableCell>
          <span className={styles.rowActions}>
            <RowAction
              kind="edit"
              label={t('offers.edit')}
              busy={state.busy}
              onAct={() => state.edit(offer)}
            />
            {offer.isActive ? (
              <RowAction
                kind="turnOff"
                label={t('offers.turnOff')}
                busy={state.busy}
                confirm={{
                  title: t('offers.confirmTurnOff'),
                  body: t('offers.confirmTurnOffBody'),
                  confirmLabel: t('offers.confirmTurnOffCta'),
                  cancelLabel: t('offers.cancel'),
                }}
                onAct={() => void state.toggle(offer)}
              />
            ) : (
              <RowAction
                kind="turnOn"
                label={t('offers.turnOn')}
                busy={state.busy}
                onAct={() => void state.toggle(offer)}
              />
            )}
            <RowAction
              kind="delete"
              label={t('offers.delete')}
              busy={state.busy}
              confirm={{
                title: t('offers.confirmDelete'),
                body: t('offers.confirmDeleteBody'),
                confirmLabel: t('offers.confirmDeleteCta'),
                cancelLabel: t('offers.cancel'),
              }}
              onAct={() => void state.remove(offer)}
            />
          </span>
        </TableCell>
      </TableRow>
    );
  };

  return (
    <div className={`${layout.page} ${styles.host}`}>
      {state.failure && !state.draft ? (
        <Callout tone="danger">{t(`offers.error.${state.failure}`)}</Callout>
      ) : null}

      <StatRow columns={4}>
        <StatTile
          label={t('offers.state.live')}
          value={count(counts.live)}
          hint={t('offers.stat.liveHint')}
          tone="lead"
        />
        <StatTile
          label={t('offers.state.scheduled')}
          value={count(counts.scheduled)}
          hint={t('offers.stat.scheduledHint')}
        />
        <StatTile label={t('offers.state.ended')} value={count(counts.ended)} hint={t('offers.stat.endedHint')} />
        <StatTile label={t('offers.state.off')} value={count(counts.off)} hint={t('offers.stat.offHint')} />
      </StatRow>

      <div className={layout.toolbar}>
        <div className={layout.toolbarFilters} role="group" aria-label={t('offers.filterLabel')}>
          {OFFER_FILTERS.map((entry) => (
            <Button key={entry} variant="quiet" aria-pressed={filter === entry} onClick={() => setFilter(entry)}>
              <span className={styles.filterLabel}>
                <span>{t(`offers.filter.${entry}`)}</span>
                <span className={styles.filterCount}>{count(counts[entry])}</span>
              </span>
            </Button>
          ))}
        </div>
        <div className={layout.toolbarEnd}>
          <Button onClick={state.startNew} aria-expanded={state.draft !== null}>
            {t('offers.new')}
          </Button>
        </div>
      </div>

      {state.offers.length === 0 ? (
        <EmptyState
          title={t('offers.empty')}
          hint={t('offers.emptyHint')}
          action={<Button variant="secondary" onClick={state.startNew}>{t('offers.new')}</Button>}
        />
      ) : shown.length === 0 ? (
        <EmptyState
          title={t('offers.noMatch')}
          hint={t('offers.noMatchHint')}
          action={
            <Button variant="secondary" onClick={() => setFilter('all')}>
              {t('offers.filter.all')}
            </Button>
          }
        />
      ) : (
        <Table label={t('offers.title')}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('offers.tableOffer')}</TableHeaderCell>
              <TableHeaderCell>{t('offers.tableDates')}</TableHeaderCell>
              <TableHeaderCell>{t('offers.tableState')}</TableHeaderCell>
              <TableHeaderCell>{''}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>{shown.map(row)}</TableBody>
        </Table>
      )}

      {state.draft ? (
        <Sheet
          title={state.draft.id ? t('offers.form.editTitle') : t('offers.form.newTitle')}
          onClose={state.cancel}
          footer={
            <div className={styles.sheetActions}>
              <Button variant="secondary" onClick={state.cancel} disabled={state.busy}>
                {t('offers.form.cancel')}
              </Button>
              <Button onClick={() => void state.save()} disabled={state.busy}>
                {state.busy ? t('offers.form.saving') : t('offers.form.save')}
              </Button>
            </div>
          }
        >
          <OfferForm state={state} />
        </Sheet>
      ) : null}
    </div>
  );
}
