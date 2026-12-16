'use client';

import { useI18n } from '@/i18n';
import layout from '@/components/ui/layout.module.css';
import { KPI_PERIODS, type KpiPeriod } from '../../domain/analytics';

/** Today / 7 days / 30 days, the windows the RPCs take. The chosen window is
 *  marked by weight and an underline, not by a filled button that would put a
 *  second crimson block on the screen. These are toggle buttons rather than a
 *  tablist: the window narrows every figure on the screen instead of switching
 *  one panel, so the honest role is a group of pressed buttons. */
export function PeriodSwitch({
  period,
  onChange,
}: {
  period: KpiPeriod;
  onChange: (period: KpiPeriod) => void;
}) {
  const { t } = useI18n();
  return (
    <div className={layout.tabs} role="group" aria-label={t('admin.analytics.periodLabel')}>
      {KPI_PERIODS.map((option) => {
        const active = option === period;
        return (
          <button
            key={option}
            type="button"
            aria-pressed={active}
            className={active ? `${layout.tab} ${layout.tabActive}` : layout.tab}
            onClick={() => onChange(option)}
          >
            {t(`admin.analytics.period.${option}`)}
          </button>
        );
      })}
    </div>
  );
}
