'use client';

import { BidiText } from '@/components/ui/BidiText';
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { REFUSAL_REASON_MAX, canRefusePart, chosenPartId } from '../../domain/refusal';
import type { OrderCardState } from '../useOrderCard';
import styles from './order-card.module.css';

/**
 * Record that the customer refused the order. It cancels the part and writes
 * the money entries, so nothing happens until the admin confirms here. Only the
 * parts the server would accept are offered (canRefusePart), and when none is in
 * that window the panel says so instead of offering a call that answers
 * wrong_step.
 */
export function RefusalPanel({ card }: { card: OrderCardState }) {
  const { t, locale } = useI18n();
  const [reasonCode, setReasonCode] = useState('');
  const [note, setNote] = useState('');
  const [partId, setPartId] = useState<string | null>(null);
  const parts = (card.parts ?? []).filter(canRefusePart);
  // The panel refreshes while it is open, so the part that was selected can
  // leave the window - another admin refused it, or the rider delivered it. A
  // stored id that is no longer offered is not a choice: fall back to the first
  // part still in the window, and to nothing when none is, so Confirm cannot
  // submit an id the server would reject while the picker shows another bag.
  const chosen = chosenPartId(parts, partId);
  // The code is what the server stores and what the payer map and the vendor
  // read; the admin's own words are a note only an admin sees.
  const reasons = card.refusalReasons ?? [];
  const chosenReason = reasonCode === '' ? reasons[0]?.code ?? '' : reasonCode;

  return (
    <div className={styles.panel}>
      <h3 className={styles.panelTitle}>{t('admin.orders.refusal.title')}</h3>
      <p className={styles.muted}>{t('admin.orders.refusal.hint')}</p>
      {card.parts === null && card.refusalFailure === null ? (
        <p className={styles.muted}>{t('common.loading')}</p>
      ) : null}
      {card.parts !== null && parts.length === 0 ? (
        <p className={styles.muted}>{t('admin.orders.refusal.noneYet')}</p>
      ) : null}
      {/* The order has more than one bag, so the admin sees which one this is -
          a one-option picker when only one of them is in the window. Nothing to
          pick from and the picker would be an empty box. */}
      {parts.length > 0 && (card.parts?.length ?? 0) > 1 ? (
        <label className={styles.muted}>
          {t('admin.orders.refusal.part')}
          <select value={chosen ?? ''} onChange={(event) => setPartId(event.target.value)}>
            {parts.map((part) => (
              <option key={part.id} value={part.id}>
                <BidiText>{locale === 'ar' ? part.vendorNameAr : part.vendorNameEn}</BidiText>
              </option>
            ))}
          </select>
        </label>
      ) : null}
      <label className={styles.muted}>
        {t('admin.orders.refusal.reason')}
        {reasons.length === 0 ? (
          <span>{t('common.loading')}</span>
        ) : (
          <select
            value={chosenReason}
            onChange={(event) => setReasonCode(event.target.value)}
          >
            {reasons.map((reason) => (
              <option key={reason.code} value={reason.code}>
                {locale === 'ar' ? reason.nameAr : reason.nameEn}
              </option>
            ))}
          </select>
        )}
      </label>
      <label className={styles.muted}>
        {t('admin.orders.refusal.note')}
        <textarea
          value={note}
          maxLength={REFUSAL_REASON_MAX}
          rows={2}
          onChange={(event) => setNote(event.target.value)}
        />
      </label>
      <span className={styles.muted}>
        {t('admin.orders.refusal.count', {
          used: formatCount(note.length, locale),
          max: formatCount(REFUSAL_REASON_MAX, locale),
        })}
      </span>
      {card.refusalFailure ? (
        <p className={styles.failure} role="alert">
          {t(`admin.orders.refusal.failure.${card.refusalFailure}`)}
        </p>
      ) : null}
      <div className={styles.panelActions}>
        <Button
          variant="ghost"
          className={styles.danger}
          disabled={card.pending || chosen === null}
          onClick={() => chosen && card.confirmRefusal(chosen, chosenReason, note)}
        >
          {t('admin.orders.refusal.confirm')}
        </Button>
        <Button variant="secondary" onClick={card.close} disabled={card.pending}>
          {t('admin.orders.refusal.keep')}
        </Button>
      </div>
    </div>
  );
}
