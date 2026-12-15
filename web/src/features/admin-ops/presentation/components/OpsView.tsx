'use client';

import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import type { AdminOpsState } from '../useAdminOps';
import { OpsPeriodSwitch } from './OpsPeriodSwitch';
import { QualityCard } from './QualityCard';
import { RefusalCostCard } from './RefusalCostCard';
import { TimingCard } from './TimingCard';

/** The operations screen: timings, vendor quality, refusal cost. */
export function OpsView({ state }: { state: AdminOpsState }) {
  const { t } = useI18n();
  // rows already on screen stay there through a refresh, and a refresh that
  // failed says so above them instead of replacing them
  const loading = state.mainStatus === 'loading' && !state.timing;
  const failed = state.mainStatus === 'error' || state.refusalStatus === 'error';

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
          title={t(state.failure === 'notAllowed' ? 'admin.ops.notAllowed' : 'admin.ops.error')}
          hint={t(
            state.failure === 'notAllowed'
              ? 'admin.ops.notAllowedHint'
              : state.failure === 'badPeriod'
                ? 'admin.analytics.badPeriodHint'
                : state.failure === 'badGroup'
                  ? 'admin.ops.badGroupHint'
                  : 'admin.ops.errorHint',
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
        <OpsPeriodSwitch period={state.period} onChange={state.setPeriod} />
        <div className={layout.toolbarEnd}>
          {/* the same secondary Refresh the other screens carry: these numbers are
              read for decisions, so they need a way to be re-read in place */}
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        </div>
      </div>
      {state.stale ? <AppStaleBanner /> : null}
      {state.timing ? <TimingCard timing={state.timing} /> : null}
      {state.quality ? <QualityCard quality={state.quality} /> : null}
      {state.refusal && state.refusalStatus === 'ready' ? (
        <RefusalCostCard refusal={state.refusal} group={state.group} onGroup={state.setGroup} />
      ) : state.refusalStatus === 'loading' ? (
        <Skeleton lines={3} />
      ) : null}
    </div>
  );
}
