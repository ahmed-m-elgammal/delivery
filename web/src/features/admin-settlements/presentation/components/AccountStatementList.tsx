'use client';

import { Button } from '@/components/ui/Button';
import { DateField } from '@/components/ui/DateField';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatDate, formatDayInWords, localDay } from '@/lib/format';
import { openingBalance, statementLines } from '../../domain/settlements';
import type { SettlementsState } from '../useSettlements';
import styles from './settlements.module.css';

const KNOWN = new Set([
  'cash_collected', 'rider_earning', 'vendor_food_due', 'platform_fee', 'refusal_fee',
  'refusal_food_due', 'promo_cost', 'settlement', 'adjustment',
]);

/** The selected account's ledger, newest first. */
export function AccountStatementList({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  // the day control stays on screen whatever the read returned, or an empty day
  // would leave no way back to the whole history
  const dayControl = (
    <div className={styles.dayRow}>
      <div className={styles.dayField}>
        <DateField label={t('admin.settlements.dayLabel')} value={state.day ?? ''} onChange={state.setDay} />
      </div>
      {state.day !== '' ? (
        <Button variant="ghost" onClick={() => state.setDay('')}>
          {t('admin.settlements.dayAll')}
        </Button>
      ) : null}
    </div>
  );
  if (!state.statement) {
    return (
      <>
        {dayControl}
        {/* a day whose read failed says so here: the control stays, so the way
            back to the whole history is on screen next to the failure */}
        {state.error ? (
          <div className={styles.note} role="status">
            <span>
              {t(
                state.day === ''
                  ? 'admin.settlements.statementFailed'
                  : 'admin.settlements.statementFailedDay',
              )}
            </span>{' '}
            <Button variant="secondary" onClick={() => state.setDay(state.day)}>
              {t('common.retry')}
            </Button>
          </div>
        ) : (
          <p className={styles.note}>{t('common.loading')}</p>
        )}
      </>
    );
  }
  if (state.statement.rows.length === 0) {
    return (
      <>
        {dayControl}
        <p className={styles.note}>
          {state.day === ''
            ? t('admin.settlements.statementEmpty')
            : t('admin.settlements.noEntriesOnDay', { day: formatDayInWords(state.day, locale) })}
        </p>
      </>
    );
  }
  // the whole history reconciles against the balance; a day's rows are a slice
  // of it, so they carry no running balance
  const lines =
    state.day === '' ? statementLines(state.statement.rows, state.statement.balancePiasters) : null;
  return (
    <>
      {dayControl}
      {/* the balance above is all-time; this says what the chosen day did to it */}
      {state.day !== '' && state.statement.movementPiasters !== null ? (
        <p className={styles.note}>
          {t('admin.settlements.movementTitle')}:{' '}
          <PriceLabel piasters={state.statement.movementPiasters} />{' · '}
          {/* the day in words beside the total: the date field above prints
              whatever the browser's locale says, 12/07 or 07/12 */}
          <span dir="ltr">{formatDayInWords(state.day, locale)}</span>
        </p>
      ) : null}
      {/* The whole history, so it reconciles: the closing line is the balance
          the form settles against, every row carries the balance it left
          behind, and the foot says what it opened on. A day window is a slice
          of the history and gets none of the three: anchoring the all-time
          balance to a slice would print figures that do not add up. */}
      {lines !== null ? (
        <div className={styles.totals}>
          <span className={styles.totalsLabel}>{t('admin.settlements.closingBalance')}</span>
          <span className={styles.totalsValue}>
            <PriceLabel piasters={state.statement.balancePiasters} />
          </span>
        </div>
      ) : null}
      <ul className={styles.statement}>
        {state.statement.rows.map((row, index) => (
          <li
            key={row.id}
            className={lines !== null ? `${styles.entry} ${styles.entryWithRunning}` : styles.entry}
          >
            <span className={styles.entryHead}>
              <span>{t(KNOWN.has(row.entryType) ? `admin.settlements.entry.${row.entryType}` : 'admin.settlements.entry.other')}</span>
              <span className={styles.meta}>
                {/* the code and the day are Latin runs: in an Arabic line the
                    bidi algorithm otherwise reorders them into each other */}
                {row.orderCode ? (
                  <>
                    <span dir="ltr">{row.orderCode}</span>
                    {' · '}
                  </>
                ) : null}
                {/* one conversion for the day, the same one the sheet's header
                    uses: slicing a UTC timestamp printed the day before for
                    every hand-in after 22:00 UTC */}
                <span dir="ltr">{formatDate(localDay(row.at), locale)}</span>
                {row.note ? ` · ${row.note}` : ''}
              </span>
            </span>
            <span className={styles.entryAmount}>
              <PriceLabel piasters={row.amountPiasters} />
            </span>
            {lines !== null ? (
              <span className={styles.entryRunning}>
                <PriceLabel piasters={lines[index]?.runningPiasters ?? 0} />
              </span>
            ) : null}
          </li>
        ))}
      </ul>
      {lines !== null && !state.hasMoreRows ? (
        <div className={styles.totals}>
          <span className={styles.totalsLabel}>{t('admin.settlements.openingBalance')}</span>
          <span className={styles.totalsValue}>
            <PriceLabel piasters={openingBalance(lines)} />
          </span>
        </div>
      ) : null}
      {state.loadOlderFailed ? (
        // the rows above are current; only the next page is missing, so the
        // retry sits at the foot of the list and nothing above it changes
        <div className={styles.note} role="status">
          <span>{t('admin.orders.loadMoreFailed')}</span>{' '}
          <Button variant="secondary" onClick={() => void state.loadOlder()}>
            {t('common.retry')}
          </Button>
        </div>
      ) : state.hasMoreRows ? (
        <Button variant="secondary" onClick={() => void state.loadOlder()}>
          {t('admin.settlements.loadOlder')}
        </Button>
      ) : null}
    </>
  );
}
