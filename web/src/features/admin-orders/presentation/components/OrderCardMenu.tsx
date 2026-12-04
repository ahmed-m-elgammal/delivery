'use client';

import { useEffect, useRef, useState } from 'react';
import { IconMore } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { canAssign, canCancel, canRefuse, telHref } from '../../domain/order-actions';
import type { AdminOrderRow, OrderStatusStep } from '../../domain/orders';
import type { CardPanel } from '../useOrderCard';
import styles from './order-card-menu.module.css';

interface OrderCardMenuProps {
  row: AdminOrderRow;
  steps: OrderStatusStep[];
  panel: CardPanel;
  onAssign: () => void;
  onCancel: () => void;
  onRefuse: () => void;
}

/** The three-dot menu: every action that is not the one primary call. */
export function OrderCardMenu({ row, steps, panel, onAssign, onCancel, onRefuse }: OrderCardMenuProps) {
  const { t } = useI18n();
  const [open, setOpen] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  const assign = canAssign(row, steps);
  const cancel = canCancel(row, steps);
  const refuse = canRefuse(row, steps);

  useEffect(() => {
    if (!open) return;
    const onPointer = (event: PointerEvent) => {
      if (!root.current?.contains(event.target as Node)) setOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setOpen(false);
    };
    document.addEventListener('pointerdown', onPointer);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onPointer);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  if (!row.rider && !assign && !cancel && !refuse) return null;

  const pick = (run: () => void) => () => {
    setOpen(false);
    run();
  };

  return (
    <div className={styles.root} ref={root}>
      <button
        type="button"
        className={styles.trigger}
        aria-haspopup="menu"
        aria-expanded={open}
        aria-label={t('admin.orders.moreActions')}
        title={t('admin.orders.moreActions')}
        onClick={() => setOpen((value) => !value)}
      >
        <IconMore />
      </button>
      {open ? (
        <ul className={styles.menu} role="menu">
          {row.rider ? (
            <li role="none">
              <a role="menuitem" className={styles.item} href={telHref(row.rider.phone)}>
                {t('admin.orders.callDriver')}
              </a>
            </li>
          ) : null}
          {assign ? (
            <li role="none">
              <button
                type="button"
                role="menuitem"
                className={styles.item}
                aria-expanded={panel === 'assign'}
                onClick={pick(onAssign)}
              >
                {t(row.rider ? 'admin.orders.reassign' : 'admin.orders.assign')}
              </button>
            </li>
          ) : null}
          {refuse ? (
            <li role="none">
              <button
                type="button"
                role="menuitem"
                className={`${styles.item} ${styles.danger}`}
                aria-expanded={panel === 'refuse'}
                onClick={pick(onRefuse)}
              >
                {t('admin.orders.refusal.menu')}
              </button>
            </li>
          ) : null}
          {cancel ? (
            <li role="none">
              <button
                type="button"
                role="menuitem"
                className={`${styles.item} ${styles.danger}`}
                aria-expanded={panel === 'cancel'}
                onClick={pick(onCancel)}
              >
                {t('admin.orders.cancel')}
              </button>
            </li>
          ) : null}
        </ul>
      ) : null}
    </div>
  );
}
