'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { itemName, type MenuItem } from '@/features/menu/domain/menu';
import { canDrag } from '../../domain/board';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/** The card's actions button: the same three actions, reachable without a pointer. */
export function CardActions({
  item,
  onMove,
  onEdit,
  onRemove,
  onClose,
}: {
  item: MenuItem;
  onMove: () => void;
  onEdit: () => void;
  onRemove: () => void;
  onClose: () => void;
}) {
  const { t, locale } = useI18n();
  const name = itemName(item, locale);
  const waiting = !canDrag(item);
  return (
    <Sheet open title={t('menuBoard.actionsTitle', { item: name })} onClose={onClose}>
      <div className={styles.actionList}>
        <Button variant="secondary" block onClick={onMove} disabled={waiting}>
          {t('menuBoard.moveTo')}
        </Button>
        <Button variant="secondary" block onClick={onEdit}>
          {t('menuBoard.editDetails')}
        </Button>
        <Button variant="ghost" block onClick={onRemove} disabled={waiting}>
          {t('details.remove')}
        </Button>
      </div>
      {waiting ? <p className={styles.sheetProblem}>{t('details.alreadyPending')}</p> : null}
    </Sheet>
  );
}
