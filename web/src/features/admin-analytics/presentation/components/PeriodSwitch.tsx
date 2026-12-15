'use client';

import { Tabs } from '@/components/ui/Tabs';
import { useI18n } from '@/i18n';
import { KPI_PERIODS, type KpiPeriod } from '../../domain/analytics';

/** Today / 7 days / 30 days, the windows the RPCs take. A tab strip, so the
 *  chosen window is marked by weight and an underline, not by a filled button
 *  that would put a second crimson block on the screen. */
export function PeriodSwitch({
  period,
  onChange,
}: {
  period: KpiPeriod;
  onChange: (period: KpiPeriod) => void;
}) {
  const { t } = useI18n();
  return (
    <Tabs
      label={t('admin.analytics.periodLabel')}
      activeKey={period}
      onSelect={(key) => onChange(key as KpiPeriod)}
      items={KPI_PERIODS.map((option) => ({
        key: option,
        label: t(`admin.analytics.period.${option}`),
      }))}
    />
  );
}
