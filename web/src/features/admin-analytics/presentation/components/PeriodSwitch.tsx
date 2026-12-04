'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { KPI_PERIODS, type KpiPeriod } from '../../domain/analytics';
import styles from './analytics.module.css';

/** Today / 7 days / 30 days, the same windows the RPCs take. */
export function PeriodSwitch({
  period,
  onChange,
}: {
  period: KpiPeriod;
  onChange: (period: KpiPeriod) => void;
}) {
  const { t } = useI18n();
  return (
    <div className={styles.periodSwitch} role="group" aria-label={t('admin.analytics.periodLabel')}>
      {KPI_PERIODS.map((option) => (
        <Button
          key={option}
          variant={option === period ? 'primary' : 'secondary'}
          aria-pressed={option === period}
          onClick={() => onChange(option)}
        >
          {t(`admin.analytics.period.${option}`)}
        </Button>
      ))}
    </div>
  );
}
