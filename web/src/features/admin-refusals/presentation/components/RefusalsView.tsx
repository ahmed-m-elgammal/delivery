'use client';

import { useState } from 'react';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatClock } from '@/lib/format';
import { stepLabelKey } from '@/lib/step-label';
import { costPiasters, payersOf, SPEC_DEFAULT, type RefusalRow } from '../../domain/refusals';
import type { AdminRefusalsState } from '../useAdminRefusals';
import styles from './refusals.module.css';

/**
 * The refusals screen: one row per decision, the policy behind it, and the one
 * correction an admin can make on a single part.
 *
 * Part-level throughout. The order code is here to find the order with; the
 * order's own status is not read at all, because a decision belongs to a part.
 */
export function RefusalsView({ state }: { state: AdminRefusalsState }) {
  const { t, locale } = useI18n();
  const [chosen, setChosen] = useState<RefusalRow | null>(null);
  const [reason, setReason] = useState('');
  const [payerFee, setPayerFee] = useState('');
  const [payerFood, setPayerFood] = useState('');
  const [note, setNote] = useState('');

  if (state.status === 'loading') return <p className={styles.muted}>{t('common.loading')}</p>;
  if (state.status === 'error') {
    return (
      <div className={styles.error} role="alert">
        <span>{t(`admin.refusals.failure.${state.failure ?? 'unavailable'}`)}</span>
        <Button variant="ghost" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.wrap}>
      <section aria-label={t('admin.refusals.list.title')}>
        <h2 className={styles.title}>{t('admin.refusals.list.title')}</h2>
        {/* The product decision, on the screen rather than in a comment: when
            one bag is refused and another is still moving, the customer's
            headline names the refused bag. Chosen here (order_tracking.dart,
            headlinePart) because a refusal is the one step that moved money. */}
        <p className={styles.muted}>{t('admin.refusals.list.headlineRule')}</p>
        {state.rows.length === 0 ? (
          <p className={styles.muted}>{t('admin.refusals.list.empty')}</p>
        ) : (
          <table className={styles.table}>
            <thead>
              <tr>
                <th>{t('admin.refusals.col.when')}</th>
                <th>{t('admin.refusals.col.order')}</th>
                <th>{t('admin.refusals.col.vendor')}</th>
                <th>{t('admin.refusals.col.customer')}</th>
                <th>{t('admin.refusals.col.reason')}</th>
                <th>{t('admin.refusals.col.actor')}</th>
                <th>{t('admin.refusals.col.cost')}</th>
                <th>{t('admin.refusals.col.payers')}</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {state.rows.map((row) => (
                <tr key={row.outcomeId}>
                  <td>{formatClock(row.at, locale)}</td>
                  <td>
                    <span>#{row.orderCode}</span>
                    {/* orders.derived_status: the order's summary, not the
                        decision. Nothing on this screen keys on it. */}
                    <span className={styles.subtle} title={t('admin.refusals.col.orderSummaryHint')}>
                      {t(stepLabelKey(row.derivedStatus))}
                    </span>
                  </td>
                  <td>{locale === 'ar' ? row.vendorNameAr : row.vendorNameEn}</td>
                  <td>{row.customerName}</td>
                  <td>{t(`admin.refusals.reason.${row.reason}`)}</td>
                  <td>{t(`admin.refusals.actor.${row.actorRole}`)}</td>
                  <td className={styles.money}>
                    <PriceLabel piasters={costPiasters(row)} />
                  </td>
                  <td>{payersOf(row).map((payer) => t(`admin.refusals.payer.${payer}`)).join(', ')}</td>
                  <td>
                    <Button
                      variant="ghost"
                      onClick={() => {
                        setChosen(row);
                        setReason(row.reason);
                        setPayerFee(row.payerFee ?? '');
                        setPayerFood(row.payerFood ?? '');
                        setNote('');
                      }}
                    >
                      {t('admin.refusals.change')}
                    </Button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>

      {chosen ? (
        <section className={styles.panel} aria-label={t('admin.refusals.change')}>
          <h2 className={styles.title}>
            {t('admin.refusals.change')} · #{chosen.orderCode}
          </h2>
          <p className={styles.muted}>{t('admin.refusals.changeHint')}</p>
          <label className={styles.field}>
            {t('admin.refusals.col.reason')}
            <select value={reason} onChange={(event) => setReason(event.target.value)}>
              {(state.policy?.reasons ?? [])
                .filter((entry) => entry.actors.includes('admin'))
                .map((entry) => (
                  <option key={entry.code} value={entry.code}>
                    {locale === 'ar' ? entry.nameAr : entry.nameEn}
                  </option>
                ))}
            </select>
          </label>
          <label className={styles.field}>
            {t('admin.refusals.payerFee')}
            <select value={payerFee} onChange={(event) => setPayerFee(event.target.value)}>
              {(state.policy?.payers ?? []).map((entry) => (
                <option key={entry.code} value={entry.code}>
                  {locale === 'ar' ? entry.nameAr : entry.nameEn}
                </option>
              ))}
            </select>
          </label>
          <label className={styles.field}>
            {t('admin.refusals.payerFood')}
            <select value={payerFood} onChange={(event) => setPayerFood(event.target.value)}>
              {(state.policy?.payers ?? []).map((entry) => (
                <option key={entry.code} value={entry.code}>
                  {locale === 'ar' ? entry.nameAr : entry.nameEn}
                </option>
              ))}
            </select>
          </label>
          <label className={styles.field}>
            {t('admin.refusals.note')}
            <input value={note} maxLength={200} onChange={(event) => setNote(event.target.value)} />
          </label>
          <div className={styles.row}>
            <Button
              disabled={state.busy}
              onClick={() =>
                void state
                  .changeOutcome(chosen.partId, reason, payerFee, payerFood, note)
                  .then(() => setChosen(null))
              }
            >
              {t('admin.refusals.changeSave')}
            </Button>
            <Button variant="ghost" onClick={() => setChosen(null)}>
              {t('common.close')}
            </Button>
          </div>
          {state.failure ? (
            <p className={styles.error} role="alert">
              {t(`admin.refusals.failure.${state.failure}`)}
            </p>
          ) : null}
        </section>
      ) : null}

      <section className={styles.panel} aria-label={t('admin.refusals.policy.title')}>
        <h2 className={styles.title}>{t('admin.refusals.policy.title')}</h2>
        <p className={styles.muted}>{t('admin.refusals.policy.hint')}</p>
        {state.policy && state.policy.rules.length === 0 ? (
          // An empty map is the spec, not a broken screen: say what it means,
          // and draw no table - a header with no rows under it reads as a
          // screen that failed to load.
          <ul className={styles.specDefault}>
            {SPEC_DEFAULT.map((line) => (
              <li key={`${line.costLine}-${line.itemClass}`}>
                {t(`admin.refusals.costLine.${line.costLine}`)} ·{' '}
                {t(`admin.refusals.itemClass.${line.itemClass}`)} →{' '}
                {t(`admin.refusals.payer.${line.payer}`)}
              </li>
            ))}
          </ul>
        ) : null}
        {state.policy && state.policy.rules.length > 0 ? (
        <table className={styles.table}>
          <thead>
            <tr>
              <th>{t('admin.refusals.policy.reason')}</th>
              <th>{t('admin.refusals.policy.costLine')}</th>
              <th>{t('admin.refusals.policy.itemClass')}</th>
              <th>{t('admin.refusals.policy.payer')}</th>
            </tr>
          </thead>
          <tbody>
            {(state.policy?.rules ?? []).map((rule) => (
              <tr key={rule.id}>
                <td>{rule.reason ? t(`admin.refusals.reason.${rule.reason}`) : t('admin.refusals.policy.anyReason')}</td>
                <td>{t(`admin.refusals.costLine.${rule.costLine}`)}</td>
                <td>{t(`admin.refusals.itemClass.${rule.itemClass}`)}</td>
                <td>{t(`admin.refusals.payer.${rule.payer}`)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        ) : null}
      </section>
    </div>
  );
}
