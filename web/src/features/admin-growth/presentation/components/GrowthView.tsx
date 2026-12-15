'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { PeriodSwitch } from '../../../admin-analytics/presentation/components/PeriodSwitch';
import type { AdminGrowthState } from '../useAdminGrowth';
import { CustomerTrendCard } from './CustomerTrendCard';
import { PromoEffectCard } from './PromoEffectCard';
import { VendorMarginCard } from './VendorMarginCard';

/** The growth screen: customer trend, promo effect, vendor margin. */
export function GrowthView({ state }: { state: AdminGrowthState }) {
  const { t } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t(state.failure === 'notAllowed' ? 'admin.analytics.notAllowed' : 'admin.analytics.error')}
          hint={t(
            state.failure === 'notAllowed'
              ? 'admin.analytics.notAllowedHint'
              : state.failure === 'badPeriod'
                ? 'admin.analytics.badPeriodHint'
                : 'admin.analytics.errorHint',
          )}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  return (
    <div className={layout.page}>
      <div className={layout.toolbar}>
        <PeriodSwitch period={state.period} onChange={state.setPeriod} />
        <div className={layout.toolbarEnd}>
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        </div>
      </div>
      {state.trend ? <CustomerTrendCard trend={state.trend} /> : null}
      {state.promo ? <PromoEffectCard promo={state.promo} /> : null}
      {state.margin ? <VendorMarginCard margin={state.margin} /> : null}
    </div>
  );
}
