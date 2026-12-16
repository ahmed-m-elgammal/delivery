'use client';

import { useI18n } from '@/i18n';
import layout from '@/components/ui/layout.module.css';
import { KPI_PERIODS, type KpiPeriod } from '../../domain/ops';

/** Today / 7 days / 30 days, the windows the operations RPCs take. Toggle
 *  buttons rather than a tablist: the window narrows every figure on the screen
 *  instead of switching one panel, so the honest role is a group of pressed
 *  buttons. */
export function OpsPeriodSwitch({
  period,
  onChange,
}: {
  period: KpiPeriod;
  onChange: (period: KpiPeriod) => void;
}) {
  const { t } = useI18n();
  return (
    <div className={layout.tabs} role="group" aria-label={t('admin.ops.periodLabel')}>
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
            {t(`admin.ops.period.${option}`)}
          </button>
        );
      })}
    </div>
  );
}
