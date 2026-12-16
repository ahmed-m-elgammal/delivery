'use client';

import { BidiText } from '@/components/ui/BidiText';
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { CANCEL_REASON_MAX } from '../../domain/order-actions';
import type { OrderCardState } from '../useOrderCard';
import styles from './order-card.module.css';

function Failure({ reason }: { reason: string | null }) {
  const { t } = useI18n();
  if (!reason) return null;
  return (
    <p className={styles.failure} role="alert">
      {t(`admin.orders.failure.${reason}`)}
    </p>
  );
}

export function AssignPanel({ card }: { card: OrderCardState }) {
  const { t, locale } = useI18n();
  return (
    <div className={styles.panel}>
      <h3 className={styles.panelTitle}>{t('admin.orders.assign.title')}</h3>
      {card.riders === null && card.failure === null ? (
        <p className={styles.muted}>{t('common.loading')}</p>
      ) : null}
      <ul className={styles.riderList}>
        {(card.riders ?? []).map((rider) => (
          <li key={rider.id} className={styles.riderRow}>
            <div className={styles.riderInfo}>
              <span className={styles.personName}>
                <BidiText>{rider.name}</BidiText>
              </span>
              <span className={styles.muted}>
                {t('admin.orders.assign.carrying', { count: formatCount(rider.activeOrders, locale) })}
              </span>
            </div>
            <Pill tone={rider.online ? 'success' : 'neutral'}>
              {t(rider.online ? 'admin.orders.assign.online' : 'admin.orders.assign.offline')}
            </Pill>
            <Button
              variant="secondary"
              disabled={!rider.online || card.pending}
              onClick={() => card.assign(rider.id)}
            >
              {t('admin.orders.assign.pick')}
            </Button>
          </li>
        ))}
      </ul>
      <Failure reason={card.failure} />
      <Button variant="ghost" onClick={card.close} disabled={card.pending}>
        {t('admin.orders.close')}
      </Button>
    </div>
  );
}

export function CancelPanel({ card }: { card: OrderCardState }) {
  const { t } = useI18n();
  const [reason, setReason] = useState('');
  return (
    <div className={styles.panel}>
      <h3 className={styles.panelTitle}>{t('admin.orders.cancel.title')}</h3>
      <p className={styles.muted}>{t('admin.orders.cancel.hint')}</p>
      <label className={styles.reasonField}>
        <span className={styles.muted}>{t('admin.orders.cancelReason')}</span>
        <textarea
          value={reason}
          maxLength={CANCEL_REASON_MAX}
          rows={2}
          placeholder={t('admin.orders.cancel.reasonPlaceholder')}
          onChange={(event) => setReason(event.target.value)}
        />
      </label>
      <Failure reason={card.failure} />
      <div className={styles.panelActions}>
        <Button
          variant="ghost"
          className={styles.danger}
          onClick={() => card.confirmCancel(reason)}
          disabled={card.pending}
        >
          {t('admin.orders.cancel.confirm')}
        </Button>
        <Button variant="secondary" onClick={card.close} disabled={card.pending}>
          {t('admin.orders.cancel.keep')}
        </Button>
      </div>
    </div>
  );
}
