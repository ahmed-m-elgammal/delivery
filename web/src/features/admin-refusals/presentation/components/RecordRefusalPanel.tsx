'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { stepLabelKey } from '@/lib/step-label';
import type { AdminRefusalsState } from '../useAdminRefusals';
import styles from './refusals.module.css';

/**
 * Record a refusal from this screen. The order is named by its code, its parts
 * come back from admin_orders_search (0136) plus order_parts, and the write is
 * admin_record_refusal (0215) with a reason CODE and a note only an admin reads.
 */
export function RecordRefusalPanel({ state }: { state: AdminRefusalsState }) {
  const { t, locale } = useI18n();
  const [orderCode, setOrderCode] = useState('');
  const [partId, setPartId] = useState<string | null>(null);
  const [reasonCode, setReasonCode] = useState('');
  const [note, setNote] = useState('');
  const adminReasons = (state.policy?.reasons ?? []).filter((reason) =>
    reason.actors.includes('admin'),
  );
  const chosenReason = reasonCode || (adminReasons[0]?.code ?? '');

  return (
      <section className={styles.panel} aria-label={t('admin.refusals.record.title')}>
        <h2 className={styles.title}>{t('admin.refusals.record.title')}</h2>
        <p className={styles.muted}>{t('admin.refusals.record.hint')}</p>
        <label className={styles.field}>
          {t('admin.refusals.record.orderCode')}
          <span className={styles.row}>
            <input value={orderCode} onChange={(event) => setOrderCode(event.target.value)} />
            <Button
              variant="ghost"
              onClick={() => {
                setPartId(null);
                void state.findParts(orderCode);
              }}
            >
              {t('admin.refusals.record.find')}
            </Button>
          </span>
        </label>
        {state.parts !== null && state.parts.length === 0 ? (
          <p className={styles.muted}>{t('admin.refusals.record.noParts')}</p>
        ) : null}
        {state.parts !== null && state.parts.length > 0 ? (
          <>
            <label className={styles.field}>
              {t('admin.refusals.record.part')}
              <select
                value={partId ?? state.parts[0]?.id ?? ''}
                onChange={(event) => setPartId(event.target.value)}
              >
                {state.parts.map((part) => (
                  <option key={part.id} value={part.id}>
                    {part.vendorName} · {t(stepLabelKey(part.statusCode))}
                  </option>
                ))}
              </select>
            </label>
            <label className={styles.field}>
              {t('admin.refusals.col.reason')}
              <select
                value={chosenReason}
                onChange={(event) => setReasonCode(event.target.value)}
              >
                {adminReasons.map((reason) => (
                  <option key={reason.code} value={reason.code}>
                    {locale === 'ar' ? reason.nameAr : reason.nameEn}
                  </option>
                ))}
              </select>
            </label>
            <label className={styles.field}>
              {t('admin.refusals.note')}
              <input
                value={note}
                maxLength={200}
                onChange={(event) => setNote(event.target.value)}
              />
            </label>
            <Button
              disabled={state.busy}
              onClick={() => {
                const chosenPart = partId ?? state.parts?.[0]?.id;
                if (!chosenPart) return;
                void state
                  .record(chosenPart, chosenReason, note)
                  .then(() => {
                    setNote('');
                    setOrderCode('');
                    // a refused part must not stay selectable after it landed
                    setPartId(null);
                  })
                  .catch(() => undefined);
              }}
            >
              {t('admin.refusals.record.save')}
            </Button>
            {state.failure && state.failureFrom === 'record' ? (
              <p className={styles.error} role="alert">
                {t(`admin.refusals.failure.${state.failure}`)}
              </p>
            ) : null}
          </>
        ) : null}
      </section>

  );
}
