'use client';

import { useEffect, useRef } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { OrderCard } from '../../../admin-orders/presentation/components/OrderCard';
import type { OrderActions } from '../../../admin-orders/domain/order-actions';
import type { AdminOrderRow, OrderStatusStep } from '../../../admin-orders/domain/orders';
import styles from './board-detail.module.css';

interface BoardDetailProps {
  row: AdminOrderRow;
  steps: OrderStatusStep[];
  now: number;
  actions: OrderActions;
  onClose: () => void;
}

/** Side sheet with the full order card: items, assign rider, cancel. */
export function BoardDetail({ row, steps, now, actions, onClose }: BoardDetailProps) {
  const { t } = useI18n();
  const sheetRef = useRef<HTMLElement>(null);

  useEffect(() => {
    sheetRef.current?.focus();
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  return (
    <div className={styles.root}>
      <div className={styles.scrim} onClick={onClose} aria-hidden="true" />
      <aside ref={sheetRef} tabIndex={-1} className={styles.sheet} role="dialog" aria-modal="true" aria-label={t('admin.board.detailsTitle')}>
        <div className={styles.bar}>
          <h2 className={styles.title}>{t('admin.board.detailsTitle')}</h2>
          <Button variant="secondary" onClick={onClose}>
            {t('admin.board.close')}
          </Button>
        </div>
        <OrderCard row={row} steps={steps} now={now} actions={actions} />
      </aside>
    </div>
  );
}
