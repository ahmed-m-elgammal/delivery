'use client';

// The bar above the queue while a store's proposals are being approved in one
// go. It never decides anything itself: it reports what is selected and hands
// the selection back to the hook, which calls the same per-item approve the
// single button calls. A bulk action that could approve something the single
// button could not would be a break, so this bar has no rule of its own.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { BulkOutcome } from '../../domain/bulkApprove';
import styles from './approvals.module.css';

export interface BulkApproveBarProps {
  /** Rows ticked right now. */
  selected: number;
  /** Every pending row the store has, ticked or not. */
  vendorTotal: number;
  /** Selected rows the single button would refuse too, so the run skips them. */
  skipped: number;
  running: boolean;
  outcome: BulkOutcome | null;
  onSelectAll: () => void;
  onClear: () => void;
  onApprove: () => void;
}

export function BulkApproveBar({
  selected,
  vendorTotal,
  skipped,
  running,
  outcome,
  onSelectAll,
  onClear,
  onApprove,
}: BulkApproveBarProps) {
  const { t, locale } = useI18n();
  const count = (value: number) => formatCount(value, locale);
  const ready = selected - skipped;
  return (
    <div className={styles.bulkBar}>
      <span className={styles.bulkCount}>
        {t('approvals.bulk.selected', { count: count(selected), total: count(vendorTotal) })}
      </span>
      {skipped > 0 ? (
        <span className={styles.bulkNote}>{t('approvals.bulk.skipped', { count: count(skipped) })}</span>
      ) : null}
      <div className={styles.bulkActions}>
        <Button variant="quiet" disabled={running || selected === vendorTotal} onClick={onSelectAll}>
          {t('approvals.bulk.selectAll', { total: count(vendorTotal) })}
        </Button>
        <Button variant="quiet" disabled={running || selected === 0} onClick={onClear}>
          {t('approvals.bulk.clear')}
        </Button>
        <Button disabled={running || ready === 0} onClick={onApprove}>
          {running ? t('approvals.bulk.working') : t('approvals.bulk.approve', { count: count(ready) })}
        </Button>
      </div>
      {outcome === null ? null : (
        <Callout tone={outcome.failed.length === 0 ? 'success' : 'danger'}>
          {outcome.failed.length === 0
            ? t('approvals.bulk.done', { approved: count(outcome.approved.length) })
            : t('approvals.bulk.partial', {
                approved: count(outcome.approved.length),
                failed: count(outcome.failed.length),
              })}
        </Callout>
      )}
    </div>
  );
}
