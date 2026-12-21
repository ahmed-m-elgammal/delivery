'use client';

// A confirmation that gave up (0244). The table has no screen, so the first
// sign of trouble is the customer on WhatsApp asking where their "paid" text
// is. This lists the ones that gave up after three attempts and lets an admin
// put one back in the outbox (finding 4).
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { Table, TableBody, TableCell, TableHead, TableHeaderCell, TableRow } from '@/components/ui/Table';
import { useI18n } from '@/i18n';
import { formatClock, formatMoney } from '@/lib/format';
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
              <TableCell numeric>{send.attempts}</TableCell>
              <TableCell>
                <span className={styles.note}>{send.lastError ?? t('admin.wallet.none')}</span>
              </TableCell>
              <TableCell>
                {send.createdAt === null ? t('admin.wallet.none') : formatClock(send.createdAt, locale)}
              </TableCell>
              <TableCell>
                <Button
                  variant="secondary"
                  disabled={state.busy}
                  onClick={() => void state.retrySend(send.id)}
                >
                  {t('admin.wallet.sends.retry')}
                </Button>
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </section>
  );
}
