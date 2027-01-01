'use client';

// The bar above the queue while a store's proposals are being approved in one
// go. It never decides anything itself: it reports what is selected, how far a
// run has got, and what came back, and hands the selection to the hook, which
// calls the same per-item approve the single button calls. A bulk action that
// could approve something the single button could not would be a break, so this
// bar has no rule of its own.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { useI18n } from '@/i18n';
import { formatCount, formatPlural } from '@/lib/format';
import type { BulkOutcome } from '../../domain/bulkApprove';
import type { BulkProgress } from '../useMenuApprovals';
import styles from './approvals.module.css';

export interface BulkApproveBarProps {
  /** Rows ticked right now. */
  selected: number;
  /** Rows of that store the screen is showing, which is what select-all covers. */
  vendorTotal: number;
  /** Selected rows the single button would refuse too, so the run skips them. */
  skipped: number;
  /** True when the selection spans two stores, or rows with no store id. */
  refused: boolean;
  /** Ticked rows the search, the filter or a chip change has hidden. Never sent. */
  hidden: number;
  /** False when the rows on screen belong to more than one store. */
  canSelectAll: boolean;
  running: boolean;
  progress: BulkProgress | null;
  /** The last run's result. Undefined counts as none: a state without it must render, not crash. */
  outcome?: BulkOutcome | null;
  onSelectAll: () => void;
  onClear: () => void;
  onApprove: () => void;
  onCancel: () => void;
}

export function BulkApproveBar({
  selected,
  vendorTotal,
  skipped,
  refused,
  hidden,
  canSelectAll,
  running,
  progress,
  outcome,
  onSelectAll,
  onClear,
  onApprove,
  onCancel,
}: BulkApproveBarProps) {
  const { t, locale } = useI18n();
  const count = (value: number) => formatCount(value, locale);
  const ready = selected - skipped;
  // the reasons a run came back short, said in words rather than counted
  // undefined is "no run yet", the same as null: the screens that build a state
  // object by hand leave it out, and reading through it blanked the page
  const result = outcome ?? null;
  const reasons = result === null ? [] : [...new Set(result.failed.map((failure) => failure.code))];
  return (
    <div className={styles.bulkBar}>
      <span className={styles.bulkCount}>
        {t('approvals.bulk.selected', { count: count(selected), total: count(vendorTotal) })}
      </span>
      {skipped > 0 ? <span className={styles.bulkNote}>{t('approvals.bulk.skipped')}</span> : null}
      <div className={styles.bulkActions}>
        <Button
          variant="quiet"
          disabled={running || vendorTotal === 0 || selected === vendorTotal || !canSelectAll}
          onClick={onSelectAll}
        >
          {t('approvals.bulk.selectAll')}
        </Button>
        {canSelectAll ? null : <span className={styles.bulkNote}>{t('approvals.bulk.pickStore')}</span>}
        <Button variant="quiet" disabled={running || selected === 0} onClick={onClear}>
          {t('approvals.bulk.clear')}
        </Button>
        {running ? (
          <Button variant="secondary" onClick={onCancel}>
            {t('approvals.bulk.stop')}
          </Button>
        ) : (
          <Button disabled={refused || ready === 0} onClick={onApprove}>
            {t('approvals.bulk.approve')}
          </Button>
        )}
      </div>

      {running && progress ? (
        // what the server said, not what the run has attempted: this line used
        // to count calls made, so 3,700 refusals read as 3,700 approvals
        <span className={styles.bulkNote} role="status">
          {t('approvals.bulk.progress', { approved: count(progress.approved), total: count(progress.total) })}
          {progress.failed > 0 ? ` · ${t('approvals.bulk.progressFailed', { failed: count(progress.failed) })}` : ''}
        </span>
      ) : null}

      {refused ? <Callout tone="warning">{t('approvals.bulk.twoStores')}</Callout> : null}
      {hidden > 0 ? (
        <Callout tone="warning">
          {formatPlural(hidden, locale, t, {
            one: 'approvals.bulk.hidden.one',
            two: 'approvals.bulk.hidden.two',
            few: 'approvals.bulk.hidden.few',
            many: 'approvals.bulk.hidden.many',
          })}
        </Callout>
      ) : null}

      {result === null ? null : (
        <Callout
          tone={result.failed.length > 0 ? 'danger' : result.notSent.length > 0 ? 'warning' : 'success'}
        >
          {result.failed.length === 0
            ? t('approvals.bulk.done', { approved: count(result.approved.length) })
            : t('approvals.bulk.partial', {
                approved: count(result.approved.length),
                failed: count(result.failed.length),
              })}
          {result.skipped.length > 0
            ? ` ${formatPlural(result.skipped.length, locale, t, {
                one: 'approvals.bulk.left.one',
                two: 'approvals.bulk.left.two',
                few: 'approvals.bulk.left.few',
                many: 'approvals.bulk.left.many',
              })}`
            : ''}
          {result.notSent.length > 0
            ? ` ${formatPlural(result.notSent.length, locale, t, {
                one: 'approvals.bulk.notSent.one',
                two: 'approvals.bulk.notSent.two',
                few: 'approvals.bulk.notSent.few',
                many: 'approvals.bulk.notSent.many',
              })}`
            : ''}
          {reasons.length === 0 ? '' : ` ${reasons.map((code) => t(`approvals.error.${code}`)).join(' · ')}`}
        </Callout>
      )}
    </div>
  );
}
