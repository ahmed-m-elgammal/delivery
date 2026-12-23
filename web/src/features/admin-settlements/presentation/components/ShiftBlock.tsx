'use client';

// The rider's running shift, at the top of the settle sheet (0248). The admin
// settles the shift he is looking at: these are that shift's figures, summed by
// the server from the shift's own ledger rows, and the button settles exactly
// them - no amount is typed here.
import { Button } from '@/components/ui/Button';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatClock } from '@/lib/format';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { shiftDirection } from '../../domain/settlements';
import type { SettlementsState } from '../useSettlements';
import styles from './settlements.module.css';

export function ShiftBlock({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  const shift = state.selected?.shift;
  // a vendor row, or a rider who is not on a shift, has nothing to settle here
  if (!shift) return null;
  const direction = shiftDirection(shift);
  // the shift offered here has ended: a running one still moves, so the server
  // refuses to settle it and the list does not offer it
  const endedAt = shift.endedAt ?? shift.startedAt;
  const paying = direction === 'out';
  const figures: [string, number][] = [
    [t('admin.settlements.shift.collected'), shift.collectedPiasters],
    [t('admin.settlements.shift.earned'), shift.earnedPiasters],
    [t(paying ? 'admin.settlements.shift.owed' : 'admin.settlements.shift.toHandIn'), Math.abs(shift.netPiasters)],
  ];
  return (
    <section className={styles.shiftBlock}>
      <h3 className={styles.statementTitle}>{t('admin.settlements.shift.title')}</h3>
      <p className={styles.meta}>
        {t('admin.settlements.shift.ended', { time: formatClock(endedAt, locale) })}
        {' · '}
        {t('admin.settlements.shift.deliveries', {
          deliveries: countNoun(t, locale, shift.orders, 'delivery'),
        })}
      </p>
      <dl className={styles.shiftFigures}>
        {figures.map(([label, piasters]) => (
          <div key={label} className={styles.shiftFigure}>
            <dt>{label}</dt>
            <dd>
              <PriceLabel piasters={piasters} />
            </dd>
          </div>
        ))}
      </dl>
      <Button
        type="button"
        disabled={state.saving || direction === null}
        onClick={() => void state.settleShift()}
      >
        {state.saving
          ? t('common.working')
          : t(paying ? 'admin.settlements.shift.pay' : 'admin.settlements.shift.settle')}
      </Button>
      {direction === null ? <p className={styles.meta}>{t('admin.settlements.shift.empty')}</p> : null}
      {state.shiftSettled !== null ? (
        <p className={styles.done} role="status">
          {t('admin.settlements.shift.done')} <PriceLabel piasters={state.shiftSettled.amountPiasters} />
        </p>
      ) : null}
    </section>
  );
}
