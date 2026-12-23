'use client';

// What has already been dealt with: the record an admin checks a complaint
// against. It carries no actions - a row here is history - and it says who
// marked it sent, because that is the name Ali would quote back to a customer.
//
// Unknown is not empty: while the first read is in flight it draws a skeleton,
// and a read that failed is a sentence. Neither may draw as "nothing dealt
// with yet".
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
import { useI18n } from '@/i18n';
import { formatDayAndClock, formatMoney } from '@/lib/format';
import type { WithdrawalRequest } from '../../domain/withdrawals';
import styles from './wallet.module.css';

export function WalletWithdrawalsRecord({
  rows,
  failed,
  loading,
}: {
  rows: WithdrawalRequest[];
  failed: boolean;
  /** the first read is still in flight */
  loading: boolean;
}) {
  const { t, locale } = useI18n();

  const money = (piasters: number | null) =>
    piasters === null ? t('admin.withdrawals.none') : formatMoney(piasters, locale, t('common.egp'));

  const asked = (row: WithdrawalRequest) =>
    row.requestedAt === null ? t('admin.withdrawals.none') : formatDayAndClock(row.requestedAt, locale);

  const sentAt = (row: WithdrawalRequest) =>
    row.sentAt === null ? t('admin.withdrawals.history.notSent') : formatDayAndClock(row.sentAt, locale);

  // the server keeps the admin's id, which is the record; a name is what an
  // admin can read, and an id that could not be turned into one says so. A row
  // that was never sent has no sender at all, and says that instead of blaming a
  // name read that was never asked for.
  const sentBy = (row: WithdrawalRequest) => {
    if (row.sentAt === null) return t('admin.withdrawals.none');
    return row.sentByName ?? t('admin.withdrawals.history.unknownAdmin');
  };

  return (
    <>
      <p className={styles.withdrawalsHint}>{t('admin.withdrawals.history.hint')}</p>
      {loading ? (
        <Skeleton lines={4} title={false} />
      ) : failed ? (
        <Callout tone="danger">{t('admin.withdrawals.history.failed')}</Callout>
      ) : rows.length === 0 ? (
        <EmptyState
          title={t('admin.withdrawals.history.empty.title')}
          hint={t('admin.withdrawals.history.empty.hint')}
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
                <span className={styles.payerName}>
                  {t('admin.withdrawals.col.asked')}: {asked(row)}
                </span>
                <span className={styles.payerName}>
                  {t('admin.withdrawals.col.sentAt')}: {sentAt(row)}
                </span>
                <span className={styles.payerName}>
                  {t('admin.withdrawals.col.sentBy')}: {sentBy(row)}
                </span>
              </li>
            ))}
          </ul>

          <Table label={t('admin.withdrawals.view.history')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.withdrawals.col.customer')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.withdrawals.col.amount')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.withdrawals.col.sendTo')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.withdrawals.col.asked')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.withdrawals.col.sentAt')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.withdrawals.col.sentBy')}</TableHeaderCell>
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
                  <TableCell>{sentAt(row)}</TableCell>
                  <TableCell>{sentBy(row)}</TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </>
      )}
    </>
  );
}
