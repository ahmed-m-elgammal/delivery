'use client';

// Dismissing says "this money is not ours". It refuses a matched message, but
// every other row - including a readable payment nobody has claimed yet - takes
// one click, and until 0252 there was no way back (finding 3). So the sheet
// names what is about to be dismissed: the amount and who sent it, in the same
// breath as the reason.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Sheet } from '@/components/ui/Sheet';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatMoney } from '@/lib/format';
import type { AdminWalletState } from '../useAdminWallet';
import styles from './wallet.module.css';

export function WalletDismissSheet({ state }: { state: AdminWalletState }) {
  const { t, locale } = useI18n();
  const [reason, setReason] = useState('');
  const message = state.dismissing;
  if (!message) return null;
  const money = (piasters: number | null) =>
    piasters === null ? t('admin.wallet.none') : formatMoney(piasters, locale, t('common.egp'));

  return (
    <Sheet
      title={t('admin.wallet.dismiss.title')}
      description={t('admin.wallet.dismiss.hint')}
      onClose={state.closeDismiss}
      footer={
        <Button variant="danger" disabled={state.busy} onClick={() => void state.dismiss(reason)}>
          {t('admin.wallet.dismiss.confirm')}
        </Button>
      }
    >
      <ul className={styles.summary}>
        <li>
          <span className={styles.summaryLabel}>{t('admin.wallet.col.amount')}</span>
          <span className={styles.payer}>{money(message.amountPiasters)}</span>
        </li>
        <li>
          <span className={styles.summaryLabel}>{t('admin.wallet.col.sender')}</span>
          <span className={styles.payer}>
            {message.payerWallet ?? message.senderId ?? t('admin.wallet.none')}
          </span>
        </li>
        <li>
          <span className={styles.summaryLabel}>{t('admin.wallet.col.reference')}</span>
          <span className={styles.payer}>{message.reference ?? t('admin.wallet.none')}</span>
        </li>
      </ul>

      <p className={styles.note}>{t('admin.wallet.dismiss.reversible')}</p>

      <TextField
        label={t('admin.wallet.dismiss.reasonLabel')}
        value={reason}
        onChange={(event) => setReason(event.target.value)}
      />
    </Sheet>
  );
}
