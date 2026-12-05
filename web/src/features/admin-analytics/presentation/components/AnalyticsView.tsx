'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { AnalyticsError } from '../../domain/analytics';
import type { AdminAnalyticsState } from '../useAdminAnalytics';
import { CashCard } from './CashCard';
import { PeriodSwitch } from './PeriodSwitch';
import { RevenueCard } from './RevenueCard';
import { RiderEconomicsCard } from './RiderEconomicsCard';
import styles from './analytics.module.css';

/** The money KPI screen: cash position, net revenue, rider economics. */
export function AnalyticsView({ state }: { state: AdminAnalyticsState }) {
  const { t } = useI18n();
  const loading = state.cashStatus === 'loading' || state.periodStatus === 'loading';
  const failed = state.cashStatus === 'error' || state.periodStatus === 'error';

  if (loading) {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (failed) {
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
      <p className={styles.note}>{t('admin.analytics.subtitle')}</p>
      {state.cash ? <CashCard cash={state.cash} /> : null}
      <div className={styles.periodRow}>
        <h2 className={styles.cardTitle}>{t('admin.analytics.periodTitle')}</h2>
        <PeriodSwitch period={state.period} onChange={state.setPeriod} />
      </div>
      {state.revenue ? (
        <RevenueCard revenue={state.revenue} economics={state.economics ?? undefined} />
      ) : null}
      {state.economics ? <RiderEconomicsCard economics={state.economics} /> : null}
    </div>
  );
}

/** Exported for the screen's own error boundary; keeps the failure class in one place. */
export function analyticsFailureOf(error: unknown) {
  return error instanceof AnalyticsError ? error.code : 'failed';
}
