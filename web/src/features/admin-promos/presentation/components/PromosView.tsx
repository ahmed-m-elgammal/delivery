'use client';

// Platform promo codes and the vendor codes waiting on a decision, on the shared
// layer: the numbers first, one tab per list, one table each, and the form in a
// side sheet so neither list moves while a code is typed.
import { useMemo, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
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
import { Tabs, panelId, tabId } from '@/components/ui/Tabs';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatDay } from '@/lib/format';
import { countNoun } from '@/features/admin-ops/domain/counts-copy';
import { cairoDayIso } from '@/features/hours/domain/hours';
import {
  PROMO_FILTERS,
  canDecide,
  filterPromos,
  type Promo,
  type PromoFilter,
  type VendorPromo,
} from '../../domain/promos';
import { PROMO_TABS, givenTotal, usesTotal, waitingVendors, type PromoTab } from '../promo-tables';
import type { AdminPromosState } from '../useAdminPromos';
import { PromoDiscount } from './PromoDiscount';
import { PromoForm } from './PromoForm';
import styles from './promos.module.css';

export function PromosView({ state }: { state: AdminPromosState }) {
  const { t, locale } = useI18n();
  const [tab, setTab] = useState<PromoTab>('platform');
  const counts = useMemo(
    () => ({
      uses: usesTotal(state.promos),
      given: givenTotal(state.promos),
      waiting: waitingVendors(state.vendorCodes),
    }),
    [state.promos, state.vendorCodes],
  );
  const count = (value: number) => formatCount(value, locale);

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
          title={t('adminPromos.loadError')}
          hint={t('adminPromos.loadErrorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  const range = (startsAt: string, expiresAt: string) =>
    t('adminPromos.range', {
      from: formatDay(cairoDayIso(new Date(startsAt).getTime()), locale),
      to: formatDay(cairoDayIso(new Date(expiresAt).getTime() - 1), locale),
    });

  const uses = (value: number, limit: number | null) =>
    limit === null
      ? count(value)
      : t('adminPromos.usesOf', {
          count: countNoun(t, locale, value, 'use'),
          limit: countNoun(t, locale, limit, 'use'),
        });

  const platformRow = (promo: Promo) => (
    <TableRow key={promo.id}>
      <TableCell>
        <span className={styles.code} dir="ltr">
          {promo.code}
        </span>
      </TableCell>
      <TableCell>
        <PromoDiscount discountType={promo.discountType} value={promo.value} />
      </TableCell>
      <TableCell muted>{t(`adminPromos.applies.${promo.appliesTo}`)}</TableCell>
      <TableCell muted>{range(promo.startsAt, promo.expiresAt)}</TableCell>
      <TableCell numeric>{uses(promo.uses, promo.totalLimit)}</TableCell>
      <TableCell numeric>
        <PriceLabel piasters={promo.discountGiven} />
      </TableCell>
      <TableCell>
        <span className={styles.state} data-state={promo.state}>
          {t(`adminPromos.state.${promo.state}`)}
        </span>
      </TableCell>
      <TableCell>
        <span className={styles.rowActions}>
          <RowAction
            kind="edit"
            label={t('adminPromos.edit')}
            busy={state.busy}
            onAct={() => state.edit(promo)}
          />
          {promo.state === 'off' ? (
            <RowAction
              kind="turnOn"
              label={t('adminPromos.turnOn')}
              busy={state.busy}
              onAct={() => void state.toggle(promo)}
            />
          ) : (
            <RowAction
              kind="turnOff"
              label={t('adminPromos.turnOff')}
              busy={state.busy}
              confirm={{
                title: t('adminPromos.confirmTurnOff'),
                body: t('adminPromos.confirmTurnOffBody'),
                confirmLabel: t('adminPromos.confirmTurnOffCta'),
                cancelLabel: t('adminPromos.cancel'),
              }}
              onAct={() => void state.toggle(promo)}
            />
          )}
        </span>
      </TableCell>
    </TableRow>
  );

  const vendorRow = (promo: VendorPromo) => (
    <TableRow key={promo.id}>
      <TableCell>
        <span className={styles.code} dir="ltr">
          {promo.code}
        </span>
      </TableCell>
      <TableCell wrap>
        <bdi>{locale === 'ar' ? promo.vendorName.ar : promo.vendorName.en}</bdi>
      </TableCell>
      <TableCell>
        <PromoDiscount discountType={promo.discountType} value={promo.value} />
      </TableCell>
      <TableCell muted>{range(promo.startsAt, promo.expiresAt)}</TableCell>
      <TableCell numeric>{uses(promo.uses, promo.totalLimit)}</TableCell>
      <TableCell numeric>
        <PriceLabel piasters={promo.discountGiven} />
      </TableCell>
      <TableCell>
        <span className={styles.state} data-state={promo.status}>
          {t(`adminPromos.vendorStatus.${promo.status}`)}
        </span>
      </TableCell>
      <TableCell>
        <span className={styles.rowActions}>
          {canDecide(promo) ? (
            <>
              <RowAction
                kind="turnOn"
                label={t('adminPromos.approve')}
                busy={state.busy}
                confirm={{
                  title: t('adminPromos.confirmApprove'),
                  body: t('adminPromos.confirmApproveBody'),
                  confirmLabel: t('adminPromos.confirmApproveCta'),
                  cancelLabel: t('adminPromos.cancel'),
                }}
                onAct={() => void state.approve(promo)}
              />
              <RowAction
                kind="turnOff"
                label={t('adminPromos.reject')}
                busy={state.busy}
                confirm={{
                  title: t('adminPromos.confirmReject'),
                  body: t('adminPromos.confirmRejectBody'),
                  confirmLabel: t('adminPromos.confirmRejectCta'),
                  cancelLabel: t('adminPromos.cancel'),
                }}
                onAct={() => void state.reject(promo)}
              />
            </>
          ) : null}
        </span>
      </TableCell>
    </TableRow>
  );

  const visible = filterPromos(state.promos, state.filter);

  return (
    <div className={layout.page}>
      {state.failure && !state.draft ? (
        <Callout tone="danger">{t(`adminPromos.error.${state.failure}`)}</Callout>
      ) : null}

      <StatRow columns={4}>
        <StatTile
          label={t('adminPromos.stat.live')}
          value={count(state.live)}
          hint={t('adminPromos.stat.liveHint')}
          tone="lead"
        />
        <StatTile label={t('adminPromos.stat.uses')} value={count(counts.uses)} hint={t('adminPromos.stat.usesHint')} />
        <StatTile
          label={t('adminPromos.stat.given')}
          value={<PriceLabel piasters={counts.given} />}
          hint={t('adminPromos.stat.givenHint')}
        />
        <StatTile
          label={t('adminPromos.stat.waiting')}
          value={count(counts.waiting)}
          hint={t('adminPromos.stat.waitingHint')}
          tone={counts.waiting > 0 ? 'alert' : 'default'}
        />
      </StatRow>

      <Tabs
        idBase="promos-tab"
        items={PROMO_TABS.map((entry) => ({ key: entry, label: t(`adminPromos.tab.${entry}`) }))}
        activeKey={tab}
        onSelect={(key) => setTab(key as PromoTab)}
        label={t('adminPromos.tabLabel')}
      />

      <div
        role="tabpanel"
        id={panelId('promos-tab', tab)}
        aria-labelledby={tabId('promos-tab', tab)}
      >

      {tab === 'platform' ? (
        <>
          <div className={layout.toolbar}>
            <div className={layout.toolbarFilters} role="group" aria-label={t('adminPromos.filterLabel')}>
              {PROMO_FILTERS.map((entry: PromoFilter) => (
                <Button
                  key={entry}
                  variant="quiet"
                  aria-pressed={state.filter === entry}
                  onClick={() => state.setFilter(entry)}
                >
                  {t(`adminPromos.filter.${entry}`)}
                </Button>
              ))}
            </div>
            <div className={layout.toolbarEnd}>
              <Button onClick={state.startNew} aria-expanded={state.draft !== null}>
                {t('adminPromos.new')}
              </Button>
            </div>
          </div>

          {state.promos.length === 0 ? (
            <EmptyState
              title={t('adminPromos.empty')}
              hint={t('adminPromos.emptyHint')}
              action={
                <Button variant="secondary" onClick={state.startNew}>
                  {t('adminPromos.new')}
                </Button>
              }
            />
          ) : visible.length === 0 ? (
            <EmptyState
              title={t('adminPromos.noMatchTitle')}
              hint={t('adminPromos.noMatchHint')}
              action={
                <Button variant="secondary" onClick={() => state.setFilter('all')}>
                  {t('adminPromos.clearFilter')}
                </Button>
              }
            />
          ) : (
            <Table label={t('adminPromos.title')}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>{t('adminPromos.tableCode')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableDiscount')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableApplies')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableDates')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('adminPromos.tableUses')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('adminPromos.given')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableState')}</TableHeaderCell>
                  <TableHeaderCell>{''}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>{visible.map(platformRow)}</TableBody>
            </Table>
          )}
        </>
      ) : (
        <>
          <p className={styles.note}>{t('adminPromos.vendorQueueHint')}</p>
          {state.vendorCodes.length === 0 ? (
            <EmptyState title={t('adminPromos.vendorQueueEmpty')} />
          ) : (
            <Table label={t('adminPromos.vendorQueue')}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>{t('adminPromos.tableCode')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableVendor')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableDiscount')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableDates')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('adminPromos.tableUses')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('adminPromos.given')}</TableHeaderCell>
                  <TableHeaderCell>{t('adminPromos.tableState')}</TableHeaderCell>
                  <TableHeaderCell>{''}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>{state.vendorCodes.map(vendorRow)}</TableBody>
            </Table>
          )}
        </>
      )}
      </div>

      {state.draft ? (
        <Sheet
          title={state.draft.id ? t('adminPromos.form.editTitle') : t('adminPromos.form.newTitle')}
          onClose={state.cancel}
          footer={
            <div className={styles.sheetActions}>
              <Button variant="secondary" onClick={state.cancel} disabled={state.busy}>
                {t('adminPromos.form.cancel')}
              </Button>
              <Button onClick={() => void state.save()} disabled={state.busy}>
                {state.busy ? t('adminPromos.form.saving') : t('adminPromos.form.save')}
              </Button>
            </div>
          }
        >
          <PromoForm state={state} />
        </Sheet>
      ) : null}
    </div>
  );
}
