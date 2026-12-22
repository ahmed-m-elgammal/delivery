'use client';

// The confirmation texts the phone was asked to send (0244), and what their
// delivery reports said. The table has no screen of its own, so the first sign
// of trouble used to be the customer on WhatsApp asking where their "paid" text
// is - and a text the gateway accepted but the phone never sent looked exactly
// like one that went out.
//
// So each row says where it stands: queued, sent, delivered, failed or
// cancelled. Delivered stays quiet - it is the ordinary case and it should not
// compete with anything. A text that did not arrive turns the error colour and
// says the word, so it is visible without opening it. And a text with no report
// says so: it is not delivered, it is sent and unconfirmed, which is the truth
// the data supports.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { Table, TableBody, TableCell, TableHead, TableHeaderCell, TableRow } from '@/components/ui/Table';
import { useI18n } from '@/i18n';
import { formatClock, formatDayAndClock, formatMoney } from '@/lib/format';
import type { AdminWalletState } from '../useAdminWallet';
import styles from './wallet.module.css';

export function WalletSendsSection({ state }: { state: AdminWalletState }) {
  const { t, locale } = useI18n();
  if (state.sendsFailed) {
    return (
      <section className={styles.sends}>
        <Callout tone="danger">{t('admin.wallet.sends.failed')}</Callout>
      </section>
    );
  }
  if (state.sends.length === 0) return null;

  return (
    <section className={styles.sends} aria-labelledby="wallet-sends">
      <h2 className={styles.blockTitle} id="wallet-sends">
        {t('admin.wallet.sends.title')}
      </h2>
      <p className={styles.note}>{t('admin.wallet.sends.hint')}</p>
      <Table plain label={t('admin.wallet.sends.title')}>
        <TableHead>
          <TableRow>
            <TableHeaderCell>{t('admin.wallet.col.order')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.sends.phone')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.col.amount')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.sends.col.delivery')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.sends.attempts')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.sends.error')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.col.received')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallet.col.actions')}</TableHeaderCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {state.sends.map((send) => (
            <TableRow key={send.id}>
              <TableCell>{send.orderCode ?? t('admin.wallet.none')}</TableCell>
              <TableCell>{send.phone ?? t('admin.wallet.none')}</TableCell>
              <TableCell numeric>
                {send.amountPiasters === null
                  ? t('admin.wallet.none')
                  : formatMoney(send.amountPiasters, locale, t('common.egp'))}
              </TableCell>
              <TableCell>
                <span className={send.deliveryState === 'failed' ? styles.late : styles.payerName}>
                  {t(`admin.wallet.sends.delivery.${send.deliveryState}`)}
                </span>
                {send.deliveredAt === null ? null : (
                  <span className={styles.payerName}>
                    {formatDayAndClock(send.deliveredAt, locale)}
                  </span>
                )}
              </TableCell>
              <TableCell numeric>{send.attempts}</TableCell>
              <TableCell>
                <span className={styles.note}>{send.lastError ?? t('admin.wallet.none')}</span>
              </TableCell>
              <TableCell>
                {send.createdAt === null ? t('admin.wallet.none') : formatClock(send.createdAt, locale)}
              </TableCell>
              <TableCell>
                {/* only a text that gave up can be put back: a delivered one is
                    not a task, and neither is one still on its way */}
                {send.deliveryState === 'failed' ? (
                  <Button
                    variant="secondary"
                    disabled={state.busy}
                    onClick={() => void state.retrySend(send.id)}
                  >
                    {t('admin.wallet.sends.retry')}
                  </Button>
                ) : (
                  <span className={styles.payerName}>{t('admin.wallet.none')}</span>
                )}
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </section>
  );
}
