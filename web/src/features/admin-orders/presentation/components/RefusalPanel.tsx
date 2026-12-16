'use client';

import { BidiText } from '@/components/ui/BidiText';
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { REFUSAL_REASON_MAX } from '../../domain/refusal';
import type { OrderCardState } from '../useOrderCard';
import styles from './order-card.module.css';

/**
 * Record that the customer refused the order. It cancels the part and writes
 * the money entries, so nothing happens until the admin confirms here.
 */
export function RefusalPanel({ card }: { card: OrderCardState }) {
  const { t, locale } = useI18n();
  const [reason, setReason] = useState('');
  const [partId, setPartId] = useState<string | null>(null);
  const parts = card.parts ?? [];
  const chosen = partId ?? parts[0]?.id ?? null;

  return (
    <div className={styles.panel}>
      <h3 className={styles.panelTitle}>{t('admin.orders.refusal.title')}</h3>
      <p className={styles.muted}>{t('admin.orders.refusal.hint')}</p>
      {card.parts === null && card.refusalFailure === null ? (
        <p className={styles.muted}>{t('common.loading')}</p>
      ) : null}
      {parts.length > 1 ? (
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
        <textarea
          value={reason}
          maxLength={REFUSAL_REASON_MAX}
          rows={2}
          onChange={(event) => setReason(event.target.value)}
        />
      </label>
      <span className={styles.muted}>
        {t('admin.orders.refusal.count', {
          used: formatCount(reason.length, locale),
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
          onClick={() => chosen && card.confirmRefusal(chosen, reason)}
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
