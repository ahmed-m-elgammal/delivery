'use client';

// Admin analytics: the money questions on one screen. Cash on hand, what the
// platform kept over the window, and what each rider earned. The window is one
// tab strip at the top; every figure under it is counted over that window.
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import type { AdminAnalyticsState } from '../useAdminAnalytics';
import { CashCard } from './CashCard';
import { PeriodSwitch } from './PeriodSwitch';
import { RevenueCard } from './RevenueCard';
import { RiderEconomicsCard } from './RiderEconomicsCard';

export function AnalyticsView({ state }: { state: AdminAnalyticsState }) {
  const { t } = useI18n();
  const loading = state.cashStatus === 'loading' || state.periodStatus === 'loading';
  const failed = state.cashStatus === 'error' || state.periodStatus === 'error';

  if (loading) {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }
  if (failed) {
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
      {state.cash ? <CashCard cash={state.cash} /> : null}
      {state.revenue ? (
        <RevenueCard revenue={state.revenue} economics={state.economics ?? undefined} />
      ) : null}
      {state.economics ? <RiderEconomicsCard economics={state.economics} /> : null}
    </div>
  );
}
