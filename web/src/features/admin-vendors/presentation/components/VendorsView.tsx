'use client';

import { useRef, useState } from 'react';
import { BarList } from '@/components/charts/BarList';
import { InsightCard, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { STATUS_FILTERS, type AdminVendor, type VendorStatus } from '../../domain/vendors';
import { createPanelStartsOpen } from '../create-panel';
import { busiestVendors, vendorStatusHint, vendorsLead } from '../plain-vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import { VendorCreateForm } from './VendorCreateForm';
import { VendorRowActions } from './VendorRowActions';
import formStyles from './vendor-form.module.css';
import styles from './vendors.module.css';

const STATUS_TONE: Record<VendorStatus, Tone> = {
  active: 'success',
  draft: 'neutral',
  suspended: 'error',
};

export function VendorsView({ state }: { state: AdminVendorsState }) {
  const { t, locale } = useI18n();
  // The form is a panel now; only an empty list opens it by itself.
  const [creating, setCreating] = useState(() => createPanelStartsOpen(state.counts.all));
  // Only a panel the admin opened takes the cursor; the one that opens by
  // itself on an empty list leaves focus where the admin left it.
  const [openedByHand, setOpenedByHand] = useState(false);
  const addButton = useRef<HTMLButtonElement>(null);

  /** Closing the panel puts the cursor back on the button that opened it. */
  const closePanel = () => {
    setOpenedByHand(false);
    setCreating(false);
    addButton.current?.focus();
  };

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
        <EmptyState title={t('admin.vendors.error')} hint={t('admin.vendors.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }
  if (state.counts.all === 0) {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.vendors.empty')} hint={t('admin.vendors.emptyHint')} />
        <VendorCreateForm state={state} />
      </div>
    );
  }

  const count = (value: number) => formatCount(value, locale);
  const nameOf = (vendor: AdminVendor) => (locale === 'ar' ? vendor.nameAr : vendor.nameEn);
  const lead = vendorsLead(state.counts, t, locale);
  const busy = busiestVendors(state.vendors, nameOf);

  return (
    <div className={styles.page}>
      <div className={styles.headerRow}>
        <p className={styles.note}>{t('admin.vendors.subtitle')}</p>
        {/* the same secondary Refresh the other screens carry: without it the
            stale state on this screen can never be entered */}
        <Button variant="secondary" onClick={state.reload}>
          {t('common.refresh')}
        </Button>
      </div>

      {state.stale ? <AppStaleBanner /> : null}

      <InsightCard title={t('admin.plain.vendors.summaryTitle')}>
        <InsightLead lead={t(lead.key, lead.vars)} means={t('admin.plain.vendors.means')} />
        <InsightTiles>
          <InsightTile
            label={t('admin.vendors.status.active')}
            value={count(state.counts.active)}
            hint={t('admin.plain.vendors.hint.active')}
          />
          <InsightTile
            label={t('admin.vendors.status.draft')}
            value={count(state.counts.draft)}
            hint={t('admin.plain.vendors.hint.draft')}
          />
          <InsightTile
            label={t('admin.vendors.status.suspended')}
            value={count(state.counts.suspended)}
            hint={t('admin.plain.vendors.hint.suspended')}
          />
        </InsightTiles>
        <h3 className={styles.subTitle}>{t('admin.plain.vendors.busyTitle')}</h3>
        <BarList
          items={busy}
          formatValue={count}
          emptyLabel={t('admin.plain.vendors.busyEmpty')}
        />
      </InsightCard>

      {state.failure ? (
        <p className={formStyles.error} role="alert">{t(`admin.vendors.failure.${state.failure}`)}</p>
      ) : null}

      <div className={styles.toolbar}>
        <div className={styles.search}>
          <TextField
            label={t('admin.vendors.search')}
            placeholder={t('admin.vendors.searchHint')}
            value={state.query}
            onChange={(event) => state.setQuery(event.target.value)}
          />
        </div>
        <Button
          ref={addButton}
          variant="primary"
          onClick={() => {
            setOpenedByHand(true);
            setCreating(true);
          }}
          aria-expanded={creating}
          aria-controls="vendor-create-panel"
        >
          {t('admin.vendors.add')}
        </Button>
        <div className={styles.filters} role="group" aria-label={t('admin.vendors.filterLabel')}>
          {STATUS_FILTERS.map((status) => (
            <Button
              key={status}
              variant={state.statusFilter === status ? 'primary' : 'secondary'}
              aria-pressed={state.statusFilter === status}
              onClick={() => state.setStatusFilter(status)}
            >
              <span className={styles.filterLabel}>
                <span>{t(`admin.vendors.status.${status}`)}</span>
                <span className={styles.count}>{count(state.counts[status])}</span>
              </span>
            </Button>
          ))}
        </div>
      </div>

      {creating ? <VendorCreateForm state={state} focusFirst={openedByHand} onClose={closePanel} /> : null}

      {state.visible.length === 0 ? (
        <EmptyState title={t('admin.vendors.noMatch')} hint={t('admin.vendors.noMatchHint')} />
      ) : (
        <ul className={styles.list}>
          {state.visible.map((vendor) => (
            <li key={vendor.id} className={styles.row}>
              <div className={styles.identity}>
                <span className={styles.name}>{nameOf(vendor)}</span>
                <span className={styles.meta}>{t(`admin.vendors.type.${vendor.typeCode}`)}</span>
                <span className={styles.rowHint}>{t(vendorStatusHint(vendor))}</span>
              </div>
              <div className={styles.pills}>
                <Pill tone={STATUS_TONE[vendor.status]}>{t(`admin.vendors.status.${vendor.status}`)}</Pill>
                <Pill tone="neutral">{t(`admin.vendors.mode.${vendor.deliveryMode}`)}</Pill>
                {vendor.isBusy ? <Pill tone="warning">{t('admin.vendors.busy')}</Pill> : null}
              </div>
              <dl className={styles.facts}>
                <div className={styles.fact}>
                  <dt>{t('admin.vendors.branches')}</dt>
                  <dd>{formatCount(vendor.branchCount, locale)}</dd>
                </div>
                <div className={styles.fact}>
                  <dt>{t('admin.vendors.ordersToday')}</dt>
                  <dd>
                    {formatCount(vendor.ordersToday, locale)}
                    {vendor.ordersTodayCancelled > 0 ? (
                      <span className={styles.factNote}>
                        {' '}
                        {formatCount(vendor.ordersTodayCancelled, locale)}{' '}
                        {t('admin.vendors.ordersTodayCancelled')}
                      </span>
                    ) : null}
                  </dd>
                </div>
              </dl>
              <VendorRowActions vendor={vendor} state={state} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
