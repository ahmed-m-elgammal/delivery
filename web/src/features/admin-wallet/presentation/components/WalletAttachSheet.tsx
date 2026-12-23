'use client';

// The attach sheet. It used to open with the transaction code already in the
// search box, and admin_orders_search has never matched a transaction code, so
// the first thing an admin saw was "no order found" - and the next thing an
// admin does with an empty result is dismiss a real payment (finding 2).
//
// So it opens with the orders this message could actually be paying: the same
// amount, open, unpaid, nearest in time first (0252). The search is still there
// underneath, for the order the amount cannot identify.
//
// A message the parser could not read has no amount, so it has no candidates -
// and 0270 says a person may still attach it, but only by saying what the
// transfer was for. That is the field below the list: without it the attach
// would be refused and the admin would have nowhere to answer.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Sheet } from '@/components/ui/Sheet';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
// money typed by an admin is parsed in one place, so 0.29 is 29 piasters here
// and on every other screen that asks for pounds
import { parsePoundsToPiasters } from '@/features/admin-money/domain/amount';
import { formatMoney } from '@/lib/format';
import type { AdminWalletState } from '../useAdminWallet';
import styles from './wallet.module.css';

export function WalletAttachSheet({ state }: { state: AdminWalletState }) {
  const { t, locale } = useI18n();
  const [query, setQuery] = useState('');
  const [typed, setTyped] = useState('');
  const message = state.attaching;
  if (!message) return null;

  const money = (piasters: number | null) =>
    piasters === null ? t('admin.wallet.none') : formatMoney(piasters, locale, t('common.egp'));

  // the amount the attach will carry: the parsed one, or the one the admin
  // states for a message nobody could read
  const stated = message.amountPiasters === null ? parsePoundsToPiasters(typed) : null;
  const amount = message.amountPiasters ?? stated;

  return (
    <Sheet
      title={t('admin.wallet.attach.title')}
      description={t('admin.wallet.attach.hint')}
      onClose={state.closeAttach}
      footer={
        <Button variant="secondary" disabled={state.busy} onClick={() => void state.findOrders(query)}>
          {t('admin.wallet.attach.find')}
        </Button>
      }
    >
      {message.amountPiasters === null ? (
        <div className={styles.sheetBlock}>
          <TextField
            label={t('admin.wallet.attach.amountLabel')}
            value={typed}
            inputMode="decimal"
            onChange={(event) => setTyped(event.target.value)}
          />
          <p className={styles.note}>{t('admin.wallet.attach.amountHint')}</p>
        </div>
      ) : null}

      <div className={styles.sheetBlock}>
        <span className={styles.blockTitle}>{t('admin.wallet.attach.suggested')}</span>
        {state.matches.length === 0 ? (
          <p className={styles.note}>
            {message.amountPiasters === null
              ? t('admin.wallet.attach.suggestedNoAmount')
              : t('admin.wallet.attach.suggestedNone', { amount: money(message.amountPiasters) })}
          </p>
        ) : (
          <ul className={styles.matches}>
            {state.matches.map((order) => (
              <li key={order.id} className={styles.match}>
                <span className={styles.payer}>{order.code}</span>
                <span className={styles.payerName}>{money(order.totalPiasters)}</span>
                <Button
                  variant="primary"
                  disabled={state.busy || amount === null}
                  onClick={() => void state.attach(message.id, order.id, stated)}
                >
                  {t('admin.wallet.attach.confirm')}
                </Button>
              </li>
            ))}
          </ul>
        )}
      </div>

      <TextField
        label={t('admin.wallet.attach.searchLabel')}
        value={query}
        onChange={(event) => setQuery(event.target.value)}
      />
    </Sheet>
  );
}
