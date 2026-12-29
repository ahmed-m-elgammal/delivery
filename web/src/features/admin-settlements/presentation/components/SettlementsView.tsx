'use client';

// Cash settlement: what each rider still owes Marketak, what Marketak owes a
// rider whose cut came out higher than the cash he collected, and what Marketak
// owes each vendor for food. One table of accounts, and the ledger and the
// handover form open in a sheet so the list keeps its place.
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconRefresh, IconWallet } from '@/components/ui/icons';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHeaderCell,
  TableHead,
  TableRow,
} from '@/components/ui/Table';
import { Tabs, panelId, tabId } from '@/components/ui/Tabs';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatClock, formatDate, formatMoney, localDay } from '@/lib/format';
import { ACCOUNT_TYPES, lastSettledAtFrom, settleDirectionFor } from '../../domain/settlements';
import type { SettlementsState } from '../useSettlements';
import { rowActionLabelKey, rowActionVariant, rowShowsAction } from '../row-action';
import { AccountStatementList } from './AccountStatementList';
import { SettleForm } from './SettleForm';
import { SettlementsInsight } from './SettlementsInsight';
import { ShiftBlock } from './ShiftBlock';
import styles from './settlements.module.css';

export function SettlementsView({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  const name = (account: { nameAr: string; nameEn: string }) =>
    locale === 'ar' ? account.nameAr : account.nameEn;
  // what the sheet's header says about the last settlement, from the ledger rows
  // it is about to list rather than from a second figure beside them
  const lastSettledAt = lastSettledAtFrom(state.statement?.rows ?? [], state.selected?.lastSettledAt ?? null);

  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          icon={<IconWallet size="md" />}
          title={t(
            state.loadFailure === 'notAllowed'
              ? 'admin.settlements.error.notAllowed'
              : 'admin.settlements.error.load',
          )}
          hint={t(
            state.loadFailure === 'notAllowed'
              ? 'admin.settlements.error.notAllowedHint'
              : 'admin.settlements.error.loadHint',
          )}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  return (
    <div className={layout.page}>
      <div className={styles.tabsRow}>
        <div className={styles.tabsGrow}>
          <Tabs
            idBase="settlements-account"
            label={t('admin.settlements.typeLabel')}
            activeKey={state.type}
            onSelect={(key) => state.setType(key as (typeof ACCOUNT_TYPES)[number])}
            items={ACCOUNT_TYPES.map((type) => ({ key: type, label: t(`admin.settlements.tab.${type}`) }))}
          />
        </div>
        <Button variant="secondary" onClick={state.reload}>
          <IconRefresh size="sm" />
          {t('common.refresh')}
        </Button>
      </div>

      <div
        role="tabpanel"
        id={panelId('settlements-account', state.type)}
        aria-labelledby={tabId('settlements-account', state.type)}
      >
      {state.stale ? <AppStaleBanner /> : null}

      {state.status === 'loading' ? (
        <>
          <Skeleton lines={1} />
          <Skeleton lines={5} title={false} />
        </>
      ) : null}

      {state.status === 'ready' && state.accounts.length === 0 ? (
        <EmptyState
          icon={<IconWallet size="md" />}
          title={t(`admin.settlements.${state.type}.empty`)}
          hint={t('admin.settlements.emptyHint')}
        />
      ) : null}

      {state.status === 'ready' && state.accounts.length > 0 ? (
        <>
          <SettlementsInsight state={state} />

          <section className={styles.listSection}>
            <Table plain label={t(`admin.settlements.tab.${state.type}`)}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>{t('admin.settlements.colAccount')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.settlements.colBalance')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.settlements.colDirection')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.settlements.colLastSettled')}</TableHeaderCell>
                  <TableHeaderCell>{''}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {state.accounts.map((account) => {
                  const active = state.selected?.accountId === account.accountId;
                  const direction = settleDirectionFor(state.type, account.balancePiasters);
                  return (
                    <TableRow key={account.accountId}>
                      <TableCell wrap>
                        <div className={styles.identity}>
                          <span className={styles.name}>{name(account)}</span>
                          {account.shift ? (
                            <span className={styles.meta}>
                              {t('admin.settlements.shift.row', {
                                time: formatClock(account.shift.endedAt ?? account.shift.startedAt, locale),
                              })}
                            </span>
                          ) : null}
                        </div>
                      </TableCell>
                      <TableCell numeric>
                        <span
                          className={
                            direction === 'out'
                              ? `${styles.balance} ${styles.balanceOut}`
                              : styles.balance
                          }
                        >
                          {account.balancePiasters < 0 ? (
                            <bdi dir="ltr">
                              {formatMoney(account.balancePiasters, locale, t('common.egp'))}
                            </bdi>
                          ) : (
                            <PriceLabel piasters={account.balancePiasters} />
                          )}
                        </span>
                      </TableCell>
                      <TableCell muted>
                        {t(
                          direction === 'in'
                            ? 'admin.settlements.direction.in'
                            : direction === 'out'
                              ? 'admin.settlements.direction.out'
                              : 'admin.settlements.direction.even',
                        )}
                      </TableCell>
                      <TableCell muted>
                        {account.lastSettledAt
                          ? formatDate(localDay(account.lastSettledAt), locale)
                          : t('admin.settlements.neverSettled')}
                      </TableCell>
                      <TableCell>
                        <div className={styles.actions}>
                          {rowShowsAction(state.type, account.balancePiasters, active) ? (
                            <Button
                              variant={rowActionVariant(active)}
                              onClick={() => state.select(active ? null : account.accountId)}
                            >
                              {t(rowActionLabelKey(active, direction))}
                            </Button>
                          ) : null}
                        </div>
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </section>
        </>
      ) : null}

      </div>

      {state.selected ? (
        <Sheet
          title={name(state.selected)}
          description={
            // the same rows the history below draws, read one way: the account's
            // own last_settled_at is a second read of the same hand-in, and the
            // two disagreed by a day for anything after 22:00 UTC
            lastSettledAt !== null
              ? `${t('admin.settlements.lastSettledLabel')} ${formatDate(localDay(lastSettledAt), locale)}`
              : t('admin.settlements.neverSettled')
          }
          onClose={() => state.select(null)}
        >
          <p className={styles.balanceLine}>
            <span className={styles.balanceLabel}>{t('admin.settlements.balanceLabel')}</span>
            <PriceLabel piasters={state.selected.balancePiasters} />
          </p>
          <ShiftBlock state={state} />
          {state.shiftSettled ? (
            <p className={styles.done} role="status">
              {t('admin.settlements.shift.done')}{' '}
              <PriceLabel piasters={state.shiftSettled.amountPiasters} />
            </p>
          ) : null}
          <SettleForm state={state} />
          <h3 className={styles.statementTitle}>{t('admin.settlements.statementTitle')}</h3>
          <AccountStatementList state={state} />
        </Sheet>
      ) : null}
    </div>
  );
}
