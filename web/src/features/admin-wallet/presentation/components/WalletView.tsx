'use client';

// The wallet ledger: one row per SMS the phone received, not just the queue.
//
// It is the record Ali reconciles a real gateway against later, so it lists
// every message with the outcome the server decided for it: matched, waiting for
// an order, unmatched (the queue), duplicate or dismissed. Filtering by outcome
// is how he uses it. Only a row that still needs a decision carries the two
// buttons; a decided row is a record, not a task - except a dismissed one,
// which can be put back, because one wrong click used to be permanent.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatDayAndClock, formatMoney } from '@/lib/format';
import { WALLET_OUTCOMES, type InboundMessage } from '../../domain/wallet';
import type { AdminWalletState } from '../wallet-state';
import { WalletAttachSheet } from './WalletAttachSheet';
import { WalletCapStrip } from './WalletCapStrip';
import { WalletDismissSheet } from './WalletDismissSheet';
import { WalletSendsSection } from './WalletSendsSection';
import { WalletWithdrawalsSection } from './WalletWithdrawalsSection';
import styles from './wallet.module.css';

export function WalletView({ state }: { state: AdminWalletState }) {
  const { t, locale } = useI18n();

  const money = (piasters: number | null) =>
    piasters === null ? t('admin.wallet.none') : formatMoney(piasters, locale, t('common.egp'));
  const when = (m: InboundMessage) => {
    const at = m.messageAt ?? m.receivedAt;
    return at === null ? t('admin.wallet.none') : formatClock(at, locale);
  };
  const undecided = (m: InboundMessage) => m.outcome === 'waiting' || m.outcome === 'unmatched';

  /**
   * The refusal, in the words that say what actually happened. "Paid back" is
   * the one refusal that names a date, and the date is the thing that tells Ali
   * which transfer it was, so it goes into the sentence; a refusal that names no
   * date gets the sentence without one rather than a blank.
   */
  const refusalLine = (key: string | null, detail: string | null) => {
    if (key === 'paidBack' && detail === null) return t('admin.wallet.failure.paidBackNoDate');
    return t(`admin.wallet.failure.${key ?? 'unknown'}`, { date: detail ?? '' });
  };
  /**
   * What a refund row says about the money: still owed, or already back on the
   * customer's balance with the date the server stamped. The date is the whole
   * point - "refunded" with no date cannot be checked against a customer who
   * says it never arrived.
   */
  const refundLine = (m: InboundMessage) => {
    if (m.refundedAt !== null) {
      // An admin's own note means a person cleared this and said how - cash over
      // the counter, a transfer back to his number. The balance sentence is only
      // true of the automatic credit, so it is only drawn when nothing was
      // written, and the date is kept either way because it is what he checks.
      if (m.refundNote) {
        return t('admin.wallet.refund.doneNoted', {
          date: formatDayAndClock(m.refundedAt, locale),
          note: m.refundNote,
        });
      }
      return t('admin.wallet.refund.doneOn', { date: formatDayAndClock(m.refundedAt, locale) });
    }
    if (m.refundOwedAt === null) return t('admin.wallet.refund.owed');
    return t('admin.wallet.refund.owedSince', { date: formatDayAndClock(m.refundOwedAt, locale) });
  };

  // one source for "is there another page": the page on screen against the
  // count the server sent, not a third field that could disagree with both
  const hasMore = state.rows.length < state.total;

  const filter = (
    <div className={styles.filters}>
      <Button
        variant={state.outcome === null ? 'primary' : 'secondary'}
        onClick={() => state.setOutcome(null)}
      >
        {t('admin.wallet.filter.all')}
      </Button>
      {WALLET_OUTCOMES.map((outcome) => (
        <Button
          key={outcome}
          variant={state.outcome === outcome ? 'primary' : 'secondary'}
          onClick={() => state.setOutcome(outcome)}
        >
          {/* the refund filter holds both "owed" and "paid" rows, so it is
              named for the money rather than for one of its two states */}
          {t(
            outcome === 'refund'
              ? 'admin.wallet.filter.refund'
              : `admin.wallet.outcome.${outcome}`,
          )}
        </Button>
      ))}
    </div>
  );

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={1} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }

  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <Callout tone="danger">{refusalLine(state.failure, state.failureDetail)}</Callout>
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={layout.page}>
      {/* the promise of 24 to 48 hours is only kept if this list is worked */}
      <WalletWithdrawalsSection
        rows={state.withdrawals}
        failed={state.withdrawalsFailed}
        busy={state.busy}
        onSent={state.markWithdrawalSent}
        onCancel={state.cancelWithdrawal}
        view={state.withdrawalsView}
        onView={state.setWithdrawalsView}
        history={state.withdrawalsHistory}
        historyFailed={state.withdrawalsHistoryFailed}
        historyLoading={state.withdrawalsHistoryLoading}
        historyTotal={state.withdrawalsHistoryTotal}
      />
      <WalletCapStrip state={state} />

      {state.failure && state.failureFrom !== 'load' ? (
        <Callout tone="danger">{refusalLine(state.failure, state.failureDetail)}</Callout>
      ) : null}

      {filter}

      {state.rows.length === 0 ? (
        state.outcome === null ? (
          <EmptyState title={t('admin.wallet.empty.title')} hint={t('admin.wallet.empty.hint')} />
        ) : (
          <EmptyState
            title={t('admin.wallet.empty.filtered.title')}
            hint={t('admin.wallet.empty.filtered.hint')}
          />
        )
      ) : (
        <>
          <div className={layout.sectionHead}>
            <span className={layout.sectionMeta}>
              {t('admin.wallet.count', {
                shown: formatCount(state.rows.length, locale),
                total: formatCount(state.total, locale),
              })}
            </span>
          </div>

          <Table label={t('admin.wallet.title')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.wallet.col.received')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.amount')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.sender')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.reference')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.order')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.wallet')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.outcome')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.message')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.wallet.col.actions')}</TableHeaderCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {state.rows.map((m) => (
                <TableRow key={m.id}>
                  <TableCell>{when(m)}</TableCell>
                  <TableCell numeric>{money(m.amountPiasters)}</TableCell>
                  <TableCell>
                    <span className={styles.payer}>
                      {m.payerWallet ?? m.senderId ?? t('admin.wallet.none')}
                    </span>
                    {m.payerName ? <span className={styles.payerName}>{m.payerName}</span> : null}
                  </TableCell>
                  <TableCell>{m.reference ?? t('admin.wallet.none')}</TableCell>
                  <TableCell>{m.matchedOrderCode ?? t('admin.wallet.none')}</TableCell>
                  <TableCell>
                    <span className={styles.payer}>{m.wallet ?? t('admin.wallet.none')}</span>
                    {m.walletUnconfigured ? (
                      <span className={styles.payerName}>{t('admin.wallet.warn.unconfigured')}</span>
                    ) : null}
                    {m.simNumber === null ? null : (
                      <span className={styles.payerName}>
                        {t('admin.wallet.col.sim')} {m.simNumber}
                      </span>
                    )}
                  </TableCell>
                  <TableCell>
                    {t(
                      m.outcome === 'refund' && m.refundedAt !== null
                        ? 'admin.wallet.outcome.refunded'
                        : `admin.wallet.outcome.${m.outcome}`,
                    )}
                    {m.outcome === 'refund' ? (
                      <span className={styles.payerName}>{refundLine(m)}</span>
                    ) : (
                      <span className={styles.payerName}>{t(`admin.wallet.parse.${m.parseStatus}`)}</span>
                    )}
                  </TableCell>
                  <TableCell>
                    <p className={styles.raw}>{m.rawText}</p>
                  </TableCell>
                  <TableCell>
                    {undecided(m) ? (
                      <div className={styles.rowActions}>
                        <Button variant="secondary" onClick={() => state.openAttach(m)}>
                          {t('admin.wallet.attach')}
                        </Button>
                        <Button variant="secondary" onClick={() => state.openDismiss(m)}>
                          {t('admin.wallet.dismiss')}
                        </Button>
                      </div>
                    ) : m.outcome === 'refund' ? (
                      m.refundedAt !== null ? (
                        <span className={styles.payerName}>{t('admin.wallet.refund.paid')}</span>
                      ) : (
                        <Button
                          variant="primary"
                          disabled={state.busy}
                          onClick={() => void state.refundPaid(m.id, m.refundClaimId)}
                        >
                          {t('admin.wallet.refund.mark')}
                        </Button>
                      )
                    ) : m.outcome === 'dismissed' ? (
                      <Button
                        variant="secondary"
                        disabled={state.busy}
                        onClick={() => void state.restore(m.id)}
                      >
                        {t('admin.wallet.restore')}
                      </Button>
                    ) : (
                      <span className={styles.payerName}>{t('admin.wallet.none')}</span>
                    )}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>

          {hasMore ? (
            <div className={styles.more}>
              <Button variant="secondary" disabled={state.loadingMore} onClick={state.loadMore}>
                {state.loadingMore ? t('common.loading') : t('admin.wallet.loadMore')}
              </Button>
            </div>
          ) : null}
        </>
      )}

      <WalletSendsSection state={state} />

      {state.attaching ? <WalletAttachSheet state={state} /> : null}
      {state.dismissing ? <WalletDismissSheet state={state} /> : null}
    </div>
  );
}
