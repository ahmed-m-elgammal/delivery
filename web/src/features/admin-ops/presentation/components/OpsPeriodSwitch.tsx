'use client';

import { Tabs } from '@/components/ui/Tabs';
import { useI18n } from '@/i18n';
import { KPI_PERIODS, type KpiPeriod } from '../../domain/ops';

/** Today / 7 days / 30 days, the windows the operations RPCs take. */
export function OpsPeriodSwitch({
  period,
  onChange,
}: {
  period: KpiPeriod;
  onChange: (period: KpiPeriod) => void;
}) {
  const { t } = useI18n();
  return (
    <Tabs
      label={t('admin.ops.periodLabel')}
      activeKey={period}
      onSelect={(key) => onChange(key as KpiPeriod)}
      items={KPI_PERIODS.map((option) => ({
        key: option,
        label: t(`admin.ops.period.${option}`),
      }))}
    />
  );
}
