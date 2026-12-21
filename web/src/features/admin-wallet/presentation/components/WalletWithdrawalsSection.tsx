'use client';

// The other half of the balance promise: the customer asked for his money back,
// and this is the list that makes sure it is sent. It sits above the ledger
// because it is the only part of the wallet page with a clock running against it.
//
// Two lists, one section: the work, and the record of what has been dealt with.
// The record is a click away rather than on the screen, because nobody works
// from it. The header speaks for whichever list is showing, and it speaks only
// when it knows: no count beside a read that has not answered, none beside a
// read that failed.
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { WithdrawalRequest } from '../../domain/withdrawals';
import type { WithdrawalView } from '../useWithdrawals';
import { WalletWithdrawalsRecord } from './WalletWithdrawalsRecord';
import { WalletWithdrawalsWaiting } from './WalletWithdrawalsWaiting';
import styles from './wallet.module.css';

export function WalletWithdrawalsSection({
  rows,
  failed,
  busy,
  onSent,
  onCancel,
  view = 'waiting',
  onView = () => {},
  history = [],
  historyFailed = false,
  historyLoading = false,
  historyTotal = null,
}: {
  rows: WithdrawalRequest[];
  failed: boolean;
  busy: boolean;
  onSent: (id: string) => Promise<boolean>;
  onCancel: (id: string, reason: string) => Promise<boolean>;
  /** which list is on screen; the waiting list is the default, and the work */
  view?: WithdrawalView;
  onView?: (view: WithdrawalView) => void;
  /** what has already been sent or refused */
  history?: WithdrawalRequest[];
  historyFailed?: boolean;
  /** the record's first read is in flight: draw that, not an empty list */
  historyLoading?: boolean;
  /** how many the record matched, when the server counts them */
  historyTotal?: number | null;
}) {
  const { t, locale } = useI18n();

  /**
   * What the record's header says. The list is a page, not everything: with the
   * server's count it says "the last N of M", and without one it says "the last
   * N" rather than "N", which would read as the whole record.
   */
  const recordCount = () =>
    historyTotal === null
      ? t('admin.withdrawals.history.countLast', { shown: formatCount(history.length, locale) })
      : t('admin.withdrawals.history.countOf', {
          shown: formatCount(history.length, locale),
          total: formatCount(historyTotal, locale),
        });

  const meta =
    view === 'history'
      ? historyFailed || historyLoading
        ? null
        : recordCount()
      : failed
        ? null
        : t('admin.withdrawals.count', { count: formatCount(rows.length, locale) });

  return (
    <section className={styles.withdrawals} aria-labelledby="wallet-withdrawals">
      <div className={styles.withdrawalsHead}>
        <h2 className={styles.withdrawalsTitle} id="wallet-withdrawals">
          {t('admin.withdrawals.title')}
        </h2>
        {/* a count beside a read that failed or has not answered is a number
            nobody has: it stays off the screen until there is one */}
        {meta === null ? null : <span className={styles.withdrawalsMeta}>{meta}</span>}
      </div>

      <div className={styles.filters}>
        <Button variant={view === 'waiting' ? 'primary' : 'secondary'} onClick={() => onView('waiting')}>
          {t('admin.withdrawals.view.waiting')}
        </Button>
        <Button variant={view === 'history' ? 'primary' : 'secondary'} onClick={() => onView('history')}>
          {t('admin.withdrawals.view.history')}
        </Button>
      </div>

      {view === 'history' ? (
        <WalletWithdrawalsRecord rows={history} failed={historyFailed} loading={historyLoading} />
      ) : (
        <WalletWithdrawalsWaiting
          rows={rows}
          failed={failed}
          busy={busy}
          onSent={onSent}
          onCancel={onCancel}
        />
      )}
    </section>
  );
}
