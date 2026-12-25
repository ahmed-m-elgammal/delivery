'use client';

import { BidiText } from '@/components/ui/BidiText';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { IconChevronDown, IconPlus } from '@/components/ui/icons';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { useI18n } from '@/i18n';
import { localName, type MenuItem } from '@/features/menu/domain/menu';
import { waitingCountText } from '../../domain/boardCounts';
import type { GridColumn as Column, PendingRow } from '../../domain/grid';
import { BoardCard } from './BoardCard';
import styles from './board.module.css';

export interface CardHandlers {
  pendingLabel: (item: MenuItem) => string | null;
  onOpen: (item: MenuItem) => void;
  onActions: (item: MenuItem) => void;
  onPress: (item: MenuItem, event: React.PointerEvent) => void;
  onMove: (event: React.PointerEvent) => void;
  onEnd: (event: React.PointerEvent) => void;
}

/**
 * One catalog as a column: its name, how many items it holds, its rows, and the
 * button that adds an item into it. The name is the way into the column, so a
 * shop with twenty catalogs can open one and read it on its own. A column the
 * shop added that has no catalog behind it yet says so and carries no rows.
 */
export function GridColumn({
  column,
  focused,
  draggingId,
  dropTarget,
  dropLabel,
  card,
  onFocus,
  onAddItem,
  onShowMore,
  onRename,
  onRemove,
  title: shown,
}: {
  column: Column;
  focused: boolean;
  draggingId: string | null;
  dropTarget: boolean;
  dropLabel: string | null;
  card: CardHandlers;
  onFocus: (key: string) => void;
  /** Missing on the column that holds items in no catalog: nothing to add into it. */
  onAddItem?: (key: string) => void;
  onShowMore: (key: string) => void;
  /** Missing on the column that is not a catalog, and on one with no catalog behind it yet. */
  onRename?: (key: string) => void;
  /** Asks to remove the catalog behind this column (0336). Missing where there is none. */
  onRemove?: (key: string) => void;
  /** Overrides the column's own name, for the column that is not a catalog. */
  title?: string;
}) {
  const { t, locale } = useI18n();
  const title = shown ?? localName(column.nameAr, column.nameEn, locale);
  const waiting = column.items.filter((item) => item.pendingEdit).length + column.pending.length;
  const rows = column.items.length + column.pending.length;

  return (
    <section
      className={`${styles.section} ${styles.column} ${focused ? styles.focused : ''} ${
        column.waiting ? styles.columnWaiting : ''
      } ${dropTarget ? styles.sectionTarget : ''}`}
      data-drop-category={column.categoryId !== null && dropTarget ? column.categoryId : undefined}
      aria-label={title}
    >
      <header className={styles.sectionHead}>
        {focused ? (
          <h2 className={styles.columnOpenName}>
            <BidiText>{title}</BidiText>
          </h2>
        ) : (
          <button type="button" className={styles.columnOpen} onClick={() => onFocus(column.key)}>
            <span className={styles.columnOpenName}>
              <BidiText>{title}</BidiText>
            </span>
            <IconChevronDown size="sm" />
          </button>
        )}
        <span className={styles.columnCount}>{countNoun(t, locale, rows, 'item')}</span>
        {onRename && column.categoryId !== null ? (
          <button type="button" className={styles.renameColumn} onClick={() => onRename(column.key)}>
            {t('menuBoard.rename')}
          </button>
        ) : null}
        {onRemove && column.categoryId !== null ? (
          <button type="button" className={styles.renameColumn} onClick={() => onRemove(column.key)}>
            {t('menuBoard.removeColumn')}
          </button>
        ) : null}
        {waiting > 0 ? <Pill tone="primary">{waitingCountText(t, locale, waiting)}</Pill> : null}
        {dropLabel ? <span className={styles.dropChip}>{dropLabel}</span> : null}
      </header>

      {column.waiting ? <p className={styles.formHint}>{t('menuBoard.waitingColumnNote')}</p> : null}

      <div className={styles.columnRows}>
        {column.items.map((item) => (
          <BoardCard
            key={item.id}
            item={item}
            pendingLabel={card.pendingLabel(item)}
            dragging={draggingId === item.id}
            onOpen={card.onOpen}
            onActions={card.onActions}
            onPress={card.onPress}
            onMove={card.onMove}
            onEnd={card.onEnd}
          />
        ))}
        {column.pending.map((row) => (
          <WaitingRow key={row.editId} row={row} />
        ))}
        {rows === 0 ? (
          <div className={styles.empty}>
            <span className={styles.emptyTitle}>{t('menuBoard.emptySection', { category: title })}</span>
            {dropTarget ? <span className={styles.emptyHint}>{t('menuBoard.emptyDrop')}</span> : null}
          </div>
        ) : null}
        {column.more > 0 ? (
          <button type="button" className={styles.more} onClick={() => onShowMore(column.key)}>
            {t('menuBoard.showMore')}
          </button>
        ) : null}
      </div>

      {onAddItem ? (
        <Button variant="secondary" className={styles.columnAdd} onClick={() => onAddItem(column.key)}>
          <IconPlus size="sm" />
          <span>{t('menuBoard.addItemHere')}</span>
        </Button>
      ) : null}
    </section>
  );
}

/**
 * An item the shop added that an admin has not approved yet. It sits in the
 * column it will land in, marked as waiting, so the shop sees its own work
 * without pretending customers can order it.
 */
export function WaitingRow({ row }: { row: PendingRow }) {
  const { t, locale } = useI18n();
  const name = localName(row.nameAr, row.nameEn, locale);
  return (
    <article className={styles.rowWaiting}>
      <div className={styles.rowWaitingBody}>
        <span className={styles.rowWaitingName}>
          <BidiText>{name === '' ? t('menuBoard.noName') : name}</BidiText>
        </span>
        <span className={styles.rowWaitingMeta}>
          <PriceLabel piasters={row.pricePiasters} /> · {t('menuBoard.waitingRow')}
        </span>
      </div>
    </article>
  );
}
