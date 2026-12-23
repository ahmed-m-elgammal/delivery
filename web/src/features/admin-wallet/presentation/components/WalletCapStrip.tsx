'use client';

// What is left in each wallet, and the one thing worse than a full wallet: a
// strip that draws nothing because the call failed and reads as "no limit".
import { Callout } from '@/components/ui/Callout';
import { useI18n } from '@/i18n';
import { formatMoney } from '@/lib/format';
import type { AdminWalletState } from '../useAdminWallet';
import styles from './wallet.module.css';

export function WalletCapStrip({ state }: { state: AdminWalletState }) {
  const { t, locale } = useI18n();
  const money = (piasters: number) => formatMoney(piasters, locale, t('common.egp'));

  if (state.capFailed) {
    return (
      <div className={styles.cap}>
        <Callout tone="danger" title={t('admin.wallet.cap.failedTitle')}>
          {t('admin.wallet.cap.failed')}
        </Callout>
      </div>
    );
  }

  const cap = state.cap;
  if (cap === null) return null;

  return (
    <div className={styles.cap}>
      {cap.offersWallet ? null : (
        <Callout tone="warning">
          {t(
            cap.reason === 'both_full_for_month'
              ? 'admin.wallet.cap.fullMonth'
              : cap.reason === 'one_out_for_month'
                ? 'admin.wallet.cap.oneOutForMonth'
                : 'admin.wallet.cap.fullDay',
          )}
        </Callout>
      )}
      <ul className={styles.capList}>
        {cap.wallets.map((w) => (
          <li key={w.wallet ?? 'main'} className={styles.capRow}>
            <span className={styles.payer}>{w.wallet ?? t('admin.wallet.none')}</span>
            <span className={styles.payerName}>
              {money(w.dayRemainingPiasters)} {t('admin.wallet.cap.dayLeft')}
            </span>
            <span className={styles.payerName}>
              {money(w.monthRemainingPiasters)} {t('admin.wallet.cap.monthLeft')}
            </span>
          </li>
        ))}
      </ul>
    </div>
  );
}
