'use client';

import { Button } from '@/components/ui/Button';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { useI18n } from '@/i18n';
import { itemName, localName, type MenuCategory, type MenuItem } from '@/features/menu/domain/menu';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/**
 * The keyboard and screen-reader path to the same move: a radio list of the
 * sections this item may go to, then the same confirmation the drag opens.
 * The item's current section is shown, disabled, so the choice is never a
 * guess about where it is now.
 */
export function MoveDialog({
  item,
  categories,
  targets,
  counts,
  choice,
  onChoose,
  onConfirm,
  onClose,
}: {
  item: MenuItem;
  categories: MenuCategory[];
  /** The sections this item may go to, from moveTargets: never its own. */
  targets: MenuCategory[];
  counts: Record<string, number>;
  choice: string | null;
  onChoose: (categoryId: string) => void;
  onConfirm: () => void;
  onClose: () => void;
}) {
  const { t, locale } = useI18n();
  const name = itemName(item, locale);
  // Nothing is selected until the vendor picks: a destination chosen for them
  // is how someone sends a move they did not mean. The item's current section
  // is shown, disabled, so the choice is never a guess about where it is now.
  const current = categories.find((category) => category.id === item.categoryId) ?? null;
  const rows = current ? [current, ...targets] : targets;
  return (
    <Sheet open title={t('menuBoard.moveDialogTitle', { item: name })} onClose={onClose}>
      <fieldset className={styles.moveList}>
        <legend className={styles.moveLegend}>{t('menuBoard.chooseCategory')}</legend>
        {rows.map((category) => {
          const isCurrent = category.id === item.categoryId;
          const count = counts[category.id] ?? 0;
          return (
            <label key={category.id} className={`${styles.moveRow} ${isCurrent ? styles.moveRowCurrent : ''}`}>
              <input
                type="radio"
                name="move-target"
                value={category.id}
                checked={choice === category.id}
                disabled={isCurrent}
                onChange={() => onChoose(category.id)}
              />
              <span className={styles.moveName} dir="auto">
                {localName(category.nameAr, category.nameEn, locale)}
              </span>
              <span className={styles.moveCount}>
                {count === 0 ? t('menuBoard.empty') : countNoun(t, locale, count, 'item')}
              </span>
            </label>
          );
        })}
      </fieldset>
      <div className={styles.sheetActions}>
        <Button onClick={onConfirm} disabled={choice === null || choice === item.categoryId}>
          {t('menuBoard.continue')}
        </Button>
        <Button variant="secondary" onClick={onClose}>
          {t('details.cancel')}
        </Button>
      </div>
    </Sheet>
  );
}
