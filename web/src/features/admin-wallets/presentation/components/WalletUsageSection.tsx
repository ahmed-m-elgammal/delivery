'use client';

// Where the limit stands: what each number has taken today and this month
// against its limit, and what is left. Every figure is the server's
// (wallet_checkout_status, 0246); this card does no arithmetic of its own and
// shows a dash where it has no answer.
import { Callout } from '@/components/ui/Callout';
import { Pill } from '@/components/ui/Pill';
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
import { formatAmountFromPiasters, formatMoney } from '@/lib/format';
import { stateOf, usageRows } from '../../domain/wallets';
import type { AdminWalletsState } from '../useAdminWallets';
import styles from './wallets.module.css';

export function WalletUsageSection({ state }: { state: AdminWalletsState }) {
  const { t, locale } = useI18n();
  const snapshot = state.snapshot;
  const checkout = snapshot?.checkout ?? null;
  const rows = usageRows(state.values, checkout);
  const money = (piasters: number) => formatMoney(piasters, locale, t('common.egp'));
  const none = t('admin.wallets.none');
  // the limits the fields above edit, so a row reads as "taken of the limit"
  const cap = (key: string) => {
    const value = state.values[key];
    return typeof value === 'number' ? value : null;
  };
  const dayCap = cap('wallet_daily_cap');
  const monthCap = cap('wallet_monthly_cap');
  // taken over the limit, each number isolated so neither moves in Arabic, and
  // one unit for the pair instead of two
  const against = (taken: number, limit: number | null) =>
    limit === null ? (
      money(taken)
    ) : (
      <>
        <bdi>{formatAmountFromPiasters(taken, locale)}</bdi>
        <span aria-hidden="true"> / </span>
        <bdi>{formatAmountFromPiasters(limit, locale)}</bdi>
        <span> {t('common.egp')}</span>
      </>
    );

  const fullCallout =
    checkout !== null && checkout.enabled && !checkout.offersWallet ? (
      <Callout tone="warning">
        {t(
          checkout.reason === 'both_full_for_month'
            ? 'admin.wallet.cap.fullMonth'
            : checkout.reason === 'one_out_for_month'
              ? 'admin.wallet.cap.oneOutForMonth'
              : 'admin.wallet.cap.fullDay',
        )}
      </Callout>
    ) : null;

  return (
    <section className={layout.section} aria-labelledby="wallets-usage">
      <header className={styles.cardHead}>
        <h2 className={layout.sectionTitle} id="wallets-usage">
          {t('admin.wallets.usage.title')}
        </h2>
        <p className={layout.sectionNote}>{t('admin.wallets.usage.hint')}</p>
      </header>

      {checkout === null ? (
        <Callout tone="warning">{t('admin.wallets.usage.unavailable')}</Callout>
      ) : null}
      {fullCallout}

      <div className={styles.usageTable}>
      <Table plain label={t('admin.wallets.usage.title')}>
        <TableHead>
          <TableRow>
            <TableHeaderCell>{t('admin.wallets.usage.col.slot')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallets.usage.col.number')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallets.usage.col.today')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallets.usage.col.leftToday')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallets.usage.col.month')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallets.usage.col.leftMonth')}</TableHeaderCell>
            <TableHeaderCell>{t('admin.wallets.usage.col.state')}</TableHeaderCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {rows.map((row) => (
            <TableRow key={row.slot}>
              <TableCell>{t(`admin.wallets.usage.slot.${row.slot}`)}</TableCell>
              <TableCell>
                {row.wallet === null ? (
                  <>
                    <span>{t('admin.wallets.notSet')}</span>
                    <span className={styles.cellHint}>{t('admin.wallets.usage.notSetHint')}</span>
                  </>
                ) : (
                  <bdi>{row.wallet}</bdi>
                )}
              </TableCell>
              <TableCell numeric>{row.usage === null ? none : against(row.usage.dayReceived, dayCap)}</TableCell>
              <TableCell numeric>{row.usage === null ? none : money(row.usage.dayRemaining)}</TableCell>
              <TableCell numeric>{row.usage === null ? none : against(row.usage.monthReceived, monthCap)}</TableCell>
              <TableCell numeric>{row.usage === null ? none : money(row.usage.monthRemaining)}</TableCell>
              <TableCell>
                {row.usage === null ? (
                  none
                ) : (
                  <Pill tone={stateOf(row.usage) === 'accepting' ? 'success' : 'warning'} dot>
                    {t(`admin.wallets.usage.state.${stateOf(row.usage)}`)}
                  </Pill>
                )}
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>
      </div>

      {/* A phone gets one card per number instead of a table it would have to
          scroll sideways: the state and the two limits are the whole point, and
          a column off the edge is a figure nobody reads. */}
      <ul className={styles.usageCards}>
        {rows.map((row) => (
          <li key={row.slot} className={styles.card}>
            <div className={styles.cardTop}>
              <span className={styles.cardSlot}>{t(`admin.wallets.usage.slot.${row.slot}`)}</span>
              {row.wallet === null ? (
                <span className={styles.cardNumber}>{t('admin.wallets.notSet')}</span>
              ) : (
                <bdi className={styles.cardNumber}>{row.wallet}</bdi>
              )}
              {row.usage === null ? null : (
                <Pill tone={stateOf(row.usage) === 'accepting' ? 'success' : 'warning'} dot>
                  {t(`admin.wallets.usage.state.${stateOf(row.usage)}`)}
                </Pill>
              )}
            </div>
            {row.usage === null ? (
              <p className={styles.note}>{t('admin.wallets.usage.notSetHint')}</p>
            ) : (
              <dl className={styles.facts}>
                <div>
                  <dt>{t('admin.wallets.usage.col.today')}</dt>
                  <dd>{against(row.usage.dayReceived, dayCap)}</dd>
                </div>
                <div>
                  <dt>{t('admin.wallets.usage.col.leftToday')}</dt>
                  <dd>{money(row.usage.dayRemaining)}</dd>
                </div>
                <div>
                  <dt>{t('admin.wallets.usage.col.month')}</dt>
                  <dd>{against(row.usage.monthReceived, monthCap)}</dd>
                </div>
                <div>
                  <dt>{t('admin.wallets.usage.col.leftMonth')}</dt>
                  <dd>{money(row.usage.monthRemaining)}</dd>
                </div>
              </dl>
            )}
          </li>
        ))}
      </ul>
    </section>
  );
}
