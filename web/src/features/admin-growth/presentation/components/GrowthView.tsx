'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { PeriodSwitch } from '../../../admin-analytics/presentation/components/PeriodSwitch';
import type { AdminGrowthState } from '../useAdminGrowth';
import { CustomerTrendCard } from './CustomerTrendCard';
import { PromoEffectCard } from './PromoEffectCard';
import { VendorMarginCard } from './VendorMarginCard';
import styles from './growth.module.css';

/** The growth screen: promo effect, vendor margin, customer trend. */
export function GrowthView({ state }: { state: AdminGrowthState }) {
  const { t } = useI18n();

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
        <EmptyState
          title={t(state.failure === 'notAllowed' ? 'admin.analytics.notAllowed' : 'admin.analytics.error')}
          hint={t(
            state.failure === 'notAllowed'
              ? 'admin.analytics.notAllowedHint'
              : state.failure === 'badPeriod'
                ? 'admin.analytics.badPeriodHint'
                : 'admin.analytics.errorHint',
          )}
        />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.growth.subtitle')}</p>
      <div className={styles.periodRow}>
        <h2 className={styles.cardTitle}>{t('admin.growth.periodTitle')}</h2>
        <PeriodSwitch period={state.period} onChange={state.setPeriod} />
      </div>
      {state.promo ? <PromoEffectCard promo={state.promo} /> : null}
      {state.margin ? <VendorMarginCard margin={state.margin} /> : null}
      {state.trend ? <CustomerTrendCard trend={state.trend} /> : null}
    </div>
  );
}
