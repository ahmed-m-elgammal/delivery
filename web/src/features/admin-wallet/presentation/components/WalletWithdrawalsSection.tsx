'use client';

// The other half of the balance promise: the customer asked for his money back,
// and this is the list that makes sure it is sent. It sits above the ledger
// because it is the only part of the wallet page with a clock running against it.
//
// Two things it must never do. It must not draw "nothing to send" when the read
// failed - a failed call is a sentence, because the alternative is an admin who
// stops looking. And it must not mark a row late with colour alone: past the
// promise the hours turn the error colour AND the row says the word.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatDayInWords, formatMoney } from '@/lib/format';
import { isLate, type WithdrawalRequest } from '../../domain/withdrawals';
import styles from './wallet.module.css';

/** The local day of a timestamp, in the shape the day formatter reads. */
function isoDay(at: Date): string {
  const month = String(at.getMonth() + 1).padStart(2, '0');
  const day = String(at.getDate()).padStart(2, '0');
  return `${at.getFullYear()}-${month}-${day}`;
}

export function WalletWithdrawalsSection({
  rows,
  failed,
  busy,
  onSent,
  onCancel,
}: {
  rows: WithdrawalRequest[];
  failed: boolean;
  busy: boolean;
  onSent: (id: string) => Promise<boolean>;
  onCancel: (id: string, reason: string) => Promise<boolean>;
}) {
  const { t, locale } = useI18n();
  const [cancelling, setCancelling] = useState<string | null>(null);
  const [reason, setReason] = useState('');
  const now = new Date();

  const money = (piasters: number | null) =>
    piasters === null ? t('admin.withdrawals.none') : formatMoney(piasters, locale, t('common.egp'));

  const waited = (row: WithdrawalRequest) => {
    if (row.hoursWaiting === null) return t('admin.withdrawals.hoursUnknown');
    if (row.hoursWaiting < 1) return t('admin.withdrawals.lessThanAnHour');
    // rounded down, so the screen never says 48 while the server counts 47.6
    return t('admin.withdrawals.hours', {
      hours: formatCount(Math.floor(row.hoursWaiting), locale),
    });
  };

  const asked = (row: WithdrawalRequest) => {
    if (row.requestedAt === null) return t('admin.withdrawals.none');
    const at = new Date(row.requestedAt);
    if (Number.isNaN(at.getTime())) return t('admin.withdrawals.none');
    const clock = formatClock(row.requestedAt, locale);
    // a bare clock on a request from two days ago reads as if it just arrived
    if (isoDay(at) === isoDay(now)) return clock;
    return `${formatDayInWords(isoDay(at), locale)} ${clock}`;
  };

  const actions = (row: WithdrawalRequest) =>
    cancelling === row.withdrawalId ? (
      <div className={styles.cancelRow}>
        <TextField
          hideLabel
          label={t('admin.withdrawals.cancelReason')}
          value={reason}
          onChange={(event) => setReason(event.target.value)}
        />
        <Button
          variant="danger"
          disabled={busy || reason.trim() === ''}
          onClick={async () => {
            // the form stays open until the server takes it: a refusal must not
            // also throw away what was typed
            if (await onCancel(row.withdrawalId, reason.trim())) {
              setCancelling(null);
              setReason('');
            }
          }}
        >
          {t('admin.withdrawals.cancelConfirm')}
        </Button>
      </div>
    ) : (
      <div className={styles.rowActions}>
        <Button variant="primary" disabled={busy} onClick={() => void onSent(row.withdrawalId)}>
          {t('admin.withdrawals.markSent')}
        </Button>
        <Button
          variant="secondary"
          disabled={busy}
          onClick={() => {
            setCancelling(row.withdrawalId);
            setReason('');
          }}
        >
          {t('admin.withdrawals.cancel')}
        </Button>
      </div>
    );

  return (
    <section className={styles.withdrawals} aria-labelledby="wallet-withdrawals">
      <div className={styles.withdrawalsHead}>
        <h2 className={styles.withdrawalsTitle} id="wallet-withdrawals">
          {t('admin.withdrawals.title')}
        </h2>
        {/* a count of zero beside a failed read says "nobody is waiting", which
            is the one thing this screen must not say when it could not ask */}
        {failed ? null : (
          <span className={styles.withdrawalsMeta}>
            {t('admin.withdrawals.count', { count: formatCount(rows.length, locale) })}
          </span>
        )}
      </div>
      <p className={styles.withdrawalsHint}>{t('admin.withdrawals.hint')}</p>

      {failed ? (
        <Callout tone="danger">{t('admin.withdrawals.failed')}</Callout>
      ) : rows.length === 0 ? (
        <EmptyState
          title={t('admin.withdrawals.empty.title')}
          hint={t('admin.withdrawals.empty.hint')}
        />
      ) : (
        <>
          <ul className={styles.withdrawalCards}>
            {rows.map((row) => (
              <li key={row.withdrawalId} className={styles.withdrawalCard}>
                <div className={styles.cardHead}>
                  <span className={styles.payer}>{row.customerName ?? t('admin.withdrawals.none')}</span>
                  <span className={styles.payer}>{money(row.amountPiasters)}</span>
                </div>
                {row.customerPhone ? (
                  <span className={styles.payerName}>{row.customerPhone}</span>
                ) : null}
                <span className={styles.payerName}>
                  {t('admin.withdrawals.col.sendTo')}: {row.destination ?? t('admin.withdrawals.none')}
                </span>
                <span className={isLate(row.hoursWaiting) ? styles.late : styles.payerName}>
                  {waited(row)}
                  {isLate(row.hoursWaiting) ? ` · ${t('admin.withdrawals.late')}` : ''}
                </span>
                {actions(row)}
              </li>
            ))}
          </ul>

            <Table label={t('admin.withdrawals.title')}>
            <TableHead>
            <TableRow>
              <TableHeaderCell>{t('admin.withdrawals.col.customer')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.withdrawals.col.amount')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.withdrawals.col.sendTo')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.withdrawals.col.asked')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.withdrawals.col.waiting')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.withdrawals.col.actions')}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {rows.map((row) => (
              <TableRow key={row.withdrawalId}>
                <TableCell>
                  <span className={styles.payer}>
                    {row.customerName ?? t('admin.withdrawals.none')}
                  </span>
                  {row.customerPhone ? (
                    <span className={styles.payerName}>{row.customerPhone}</span>
                  ) : null}
                </TableCell>
                <TableCell numeric>{money(row.amountPiasters)}</TableCell>
                <TableCell>
                  <span className={styles.payer}>{row.destination ?? t('admin.withdrawals.none')}</span>
                  {row.method ? <span className={styles.payerName}>{row.method}</span> : null}
                </TableCell>
                <TableCell>{asked(row)}</TableCell>
                <TableCell>
                  <span className={isLate(row.hoursWaiting) ? styles.late : undefined}>
                    {waited(row)}
                  </span>
                  {isLate(row.hoursWaiting) ? (
                    <span className={styles.lateWord}>{t('admin.withdrawals.late')}</span>
                  ) : null}
                </TableCell>
                <TableCell>{actions(row)}</TableCell>
              </TableRow>
            ))}
            </TableBody>
          </Table>
        </>
      )}
    </section>
  );
}
