'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { STATUS_FILTERS, type VendorStatus } from '../../domain/vendors';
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

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.vendors.subtitle')}</p>
      <VendorCreateForm state={state} />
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
                <span className={styles.count}>{formatCount(state.counts[status], locale)}</span>
              </span>
            </Button>
          ))}
        </div>
      </div>

      {state.visible.length === 0 ? (
        <EmptyState title={t('admin.vendors.noMatch')} hint={t('admin.vendors.noMatchHint')} />
      ) : (
        <ul className={styles.list}>
          {state.visible.map((vendor) => (
            <li key={vendor.id} className={styles.row}>
              <div className={styles.identity}>
                <span className={styles.name}>{locale === 'ar' ? vendor.nameAr : vendor.nameEn}</span>
                <span className={styles.meta}>{t(`admin.vendors.type.${vendor.typeCode}`)}</span>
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
                  <dd>{formatCount(vendor.ordersToday, locale)}</dd>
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
