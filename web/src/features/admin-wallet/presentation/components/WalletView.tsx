'use client';

// The wallet ledger: one row per SMS the phone received, not just the queue.
//
// It is the record Ali reconciles a real gateway against later, so it lists
// every message with the outcome the server decided for it: matched, waiting for
// an order, unmatched (the queue), duplicate or dismissed. Filtering by outcome
// is how he uses it. Only a row that still needs a decision carries the two
// buttons; a decided row is a record, not a task.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatClock, formatMoney } from '@/lib/format';
import { WALLET_OUTCOMES, type InboundMessage } from '../../domain/wallet';
import type { AdminWalletState } from '../useAdminWallet';
import styles from './wallet.module.css';

export function WalletView({ state }: { state: AdminWalletState }) {
  const { t, locale } = useI18n();
  const [attaching, setAttaching] = useState<InboundMessage | null>(null);
  const [dismissing, setDismissing] = useState<InboundMessage | null>(null);
  const [query, setQuery] = useState('');
  const [reason, setReason] = useState('');

  const money = (piasters: number | null) =>
    piasters === null ? t('admin.wallet.none') : formatMoney(piasters, locale, t('common.egp'));
  const when = (m: InboundMessage) => {
    const at = m.messageAt ?? m.receivedAt;
    return at === null ? t('admin.wallet.none') : formatClock(at, locale);
  };
  const undecided = (m: InboundMessage) => m.outcome === 'waiting' || m.outcome === 'unmatched';
  const cap = state.cap;
  const capStrip =
    cap === null ? null : (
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
          {t(`admin.wallet.outcome.${outcome}`)}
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
        <Callout tone="danger">
          {t(`admin.wallet.failure.${state.failure ?? 'unknown'}`)}
        </Callout>
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  if (state.rows.length === 0) {
    return (
      <div className={layout.page}>
        {capStrip}
        {filter}
        {state.outcome === null ? (
          <EmptyState title={t('admin.wallet.empty.title')} hint={t('admin.wallet.empty.hint')} />
        ) : (
          <EmptyState
            title={t('admin.wallet.empty.filtered.title')}
            hint={t('admin.wallet.empty.filtered.hint')}
          />
        )}
      </div>
    );
  }

  return (
    <div className={layout.page}>
      {capStrip}

      {state.failure && state.failureFrom !== 'load' ? (
        <Callout tone="danger">{t(`admin.wallet.failure.${state.failure}`)}</Callout>
      ) : null}

      {filter}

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
                <span className={styles.payer}>{m.payerWallet ?? m.senderId ?? t('admin.wallet.none')}</span>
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
                {t(`admin.wallet.outcome.${m.outcome}`)}
                <span className={styles.payerName}>{t(`admin.wallet.parse.${m.parseStatus}`)}</span>
              </TableCell>
              <TableCell>
                <p className={styles.raw}>{m.rawText}</p>
              </TableCell>
              <TableCell>
                {undecided(m) ? (
                  <div className={styles.rowActions}>
                    <Button
                      variant="secondary"
                      onClick={() => {
                        setQuery(m.reference ?? '');
                        setAttaching(m);
                      }}
                    >
                      {t('admin.wallet.attach')}
                    </Button>
                    <Button
                      variant="secondary"
                      onClick={() => {
                        setReason('');
                        setDismissing(m);
                      }}
                    >
                      {t('admin.wallet.dismiss')}
                    </Button>
                  </div>
                ) : (
                  <span className={styles.payerName}>{t('admin.wallet.none')}</span>
                )}
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>

      {attaching ? (
        <Sheet
          title={t('admin.wallet.attach.title')}
          description={t('admin.wallet.attach.hint')}
          onClose={() => {
            setAttaching(null);
            state.clearMatches();
          }}
          footer={
            <Button
              variant="secondary"
              disabled={state.busy}
              onClick={() => void state.findOrders(query)}
            >
              {t('admin.wallet.attach.find')}
            </Button>
          }
        >
          <TextField
            label={t('admin.wallet.attach.searchLabel')}
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
          {state.matches.length === 0 ? (
            <p className={styles.note}>{t('admin.wallet.attach.noMatches')}</p>
          ) : (
            <ul className={styles.matches}>
              {state.matches.map((order) => (
                <li key={order.id} className={styles.match}>
                  <span>{order.code}</span>
                  <span>{money(order.totalPiasters)}</span>
                  <Button
                    variant="primary"
                    disabled={state.busy}
                    onClick={async () => {
                      if (await state.attach(attaching.id, order.id)) setAttaching(null);
                    }}
                  >
                    {t('admin.wallet.attach.confirm')}
                  </Button>
                </li>
              ))}
            </ul>
          )}
        </Sheet>
      ) : null}

      {dismissing ? (
        <Sheet
          title={t('admin.wallet.dismiss.title')}
          description={t('admin.wallet.dismiss.hint')}
          onClose={() => setDismissing(null)}
          footer={
            <Button
              variant="secondary"
              disabled={state.busy}
              onClick={async () => {
                if (await state.dismiss(dismissing.id, reason)) setDismissing(null);
              }}
            >
              {t('admin.wallet.dismiss.confirm')}
            </Button>
          }
        >
          <TextField
            label={t('admin.wallet.dismiss.reasonLabel')}
            value={reason}
            onChange={(event) => setReason(event.target.value)}
          />
        </Sheet>
      ) : null}
    </div>
  );
}
