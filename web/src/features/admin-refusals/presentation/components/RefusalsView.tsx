'use client';

import { useState } from 'react';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatClock } from '@/lib/format';
import { stepLabelKey } from '@/lib/step-label';
import { payerSegments } from '@/features/admin-audit/domain/auditSegments';
import { costPiasters, parseEgpAmount, type RefusalRow } from '../../domain/refusals';
import type { AdminRefusalsState } from '../useAdminRefusals';
import { PolicyPanel } from './PolicyPanel';
import { RecordRefusalPanel } from './RecordRefusalPanel';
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
  const [waiveAmount, setWaiveAmount] = useState('');
  const [waiveFailure, setWaiveFailure] = useState<string | null>(null);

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
        {/* The rule the app follows, on the screen rather than in a comment:
            the customer's headline names the bag still moving, and the refusal
            only when nothing is moving (order_tracking.dart, headlinePart). */}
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
                  <td>
                    {payerSegments([row.payerFee, row.payerFood, row.payerReturnable]).length === 0
                      ? t('admin.refusals.payer.none')
                      : payerSegments([row.payerFee, row.payerFood, row.payerReturnable])
                          .map(
                            (segment) =>
                              `${segment.labelKey ? t(segment.labelKey) : ''}: ${
                                segment.valueKey ? t(segment.valueKey) : ''
                              }`,
                          )
                          .join(' · ')}
                  </td>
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
              {/* the server takes null for "nobody"; without this option the
                  browser shows the first payer and the panel misreports the row */}
              <option value="">{t('admin.refusals.payer.none')}</option>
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
              <option value="">{t('admin.refusals.payer.none')}</option>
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
              onClick={() => {
                // the panel closes on success only: a rejected correction used
                // to close and say nothing, which reads as done
                void state
                  .changeOutcome(chosen.partId, reason, payerFee, payerFood, note)
                  .then(() => setChosen(null))
                  .catch(() => undefined);
              }}
            >
              {t('admin.refusals.changeSave')}
            </Button>
            <Button variant="ghost" onClick={() => setChosen(null)}>
              {t('common.close')}
            </Button>
          </div>
          {state.failure && (state.failureFrom === 'change' || state.failureFrom === 'waive') ? (
            <p className={styles.error} role="alert">
              {t(`admin.refusals.failure.${state.failure}`)}
            </p>
          ) : null}

          {/* The waiver: a charged refusal keeps place_order refusing this
              customer for ever (0035:96-100), and nothing else clears it. */}
          <h3 className={styles.title}>{t('admin.refusals.waive.title')}</h3>
          <p className={styles.muted}>{t('admin.refusals.waive.hint')}</p>
          <label className={styles.field}>
            {t('admin.refusals.waive.amount')}
            <input
              inputMode="decimal"
              value={waiveAmount}
              onChange={(event) => setWaiveAmount(event.target.value)}
            />
          </label>
          <div className={styles.row}>
            <Button
              disabled={state.busy || chosen.customerId === ''}
              onClick={() => {
                // one reader for what was typed: Arabic-Indic digits and a
                // comma both count, and an amount it cannot read says so
                // instead of closing nothing in silence
                const piasters = parseEgpAmount(waiveAmount);
                if (piasters === null) {
                  setWaiveFailure('invalidAmount');
                  return;
                }
                setWaiveFailure(null);
                void state
                  .waive(chosen.customerId, piasters, note)
                  .then(() => {
                    setWaiveAmount('');
                    setChosen(null);
                  })
                  .catch(() => undefined);
              }}
            >
              {t('admin.refusals.waive.save')}
            </Button>
          </div>
          {waiveFailure ? (
            <p className={styles.error} role="alert">
              {t(`admin.refusals.waive.failure.${waiveFailure}`)}
            </p>
          ) : null}
        </section>
      ) : null}

      <RecordRefusalPanel state={state} />
      <PolicyPanel state={state} />
    </div>
  );
}
