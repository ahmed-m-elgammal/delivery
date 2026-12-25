'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconPlus } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { localName } from '@/features/menu/domain/menu';
import { isDropTarget } from '../../domain/board';
import { columnByKey, type GridColumn as Column } from '../../domain/grid';
import type { MenuBoardState } from '../useMenuBoard';
import { LibraryOpenButton } from '@/features/item-library/presentation/components/LibrarySheet';
import { GridColumn, type CardHandlers } from './GridColumn';
import styles from './board.module.css';

/**
 * The grid itself: one column per catalog, the two add buttons at the end of the
 * columns, and - when a column is opened - that column alone, full width, with a
 * way back. Items in no catalog keep a column of their own so nothing disappears
 * from the menu screen.
 */
export function MenuGridView({ state, card }: { state: MenuBoardState; card: CardHandlers }) {
  const { t, locale } = useI18n();
  const dragging = state.drag;
  const focused = columnByKey(state.grid, state.focused);

  const dropProps = (column: Column) => {
    const target =
      dragging !== null && column.categoryId !== null
        ? isDropTarget(dragging.item, column.categoryId, state.categories)
        : false;
    return {
      dropTarget: target,
      dropLabel:
        target && dragging?.over?.kind === 'section' && dragging.over.categoryId === column.categoryId
          ? t('menuBoard.dropLabel', {
              category: localName(column.nameAr, column.nameEn, locale),
            })
          : null,
    };
  };

  if (focused) {
    return (
      <>
        <div className={styles.focusedBar}>
          <Button variant="secondary" onClick={state.showGrid}>
            {t('menuBoard.backToGrid')}
          </Button>
          <span className={styles.formHint}>{t('menuBoard.focusedHint')}</span>
        </div>
        <div className={styles.grid}>
          <GridColumn
            column={focused}
            focused
            draggingId={dragging?.item.id ?? null}
            card={card}
            onFocus={state.focusColumn}
            onAddItem={state.openAddItem}
            onShowMore={state.showMore}
            onRename={state.openRename}
            onRemove={state.openRemoveColumn}
            {...dropProps(focused)}
          />
        </div>
      </>
    );
  }

  const empty =
    state.grid.columns.length === 0 &&
    state.grid.loose.length === 0 &&
    state.grid.loosePending.length === 0;

  return (
    <>
      {empty ? (
        <EmptyState title={t('menu.noItemsTitle')} hint={t('menu.noItemsHint')} />
      ) : null}
      <div className={`${styles.grid} ${dragging ? styles.boardDragging : ''}`}>
        {state.grid.columns.map((column) => (
          <GridColumn
            key={column.key}
            column={column}
            focused={false}
            draggingId={dragging?.item.id ?? null}
            card={card}
            onFocus={state.focusColumn}
            onAddItem={state.openAddItem}
            onShowMore={state.showMore}
            onRename={state.openRename}
            onRemove={state.openRemoveColumn}
            {...dropProps(column)}
          />
        ))}
        {state.grid.loose.length > 0 || state.grid.loosePending.length > 0 ? (
          <GridColumn
            column={{
              key: 'loose',
              categoryId: null,
              nameAr: '',
              nameEn: '',
              items: state.grid.loose,
              pending: state.grid.loosePending,
              more: 0,
              waiting: false,
            }}
            title={t('menuBoard.noSection')}
            focused={false}
            draggingId={dragging?.item.id ?? null}
            dropTarget={false}
            dropLabel={null}
            card={card}
            onFocus={state.focusColumn}
            onShowMore={state.showMore}
          />
        ) : null}
        <div className={styles.gridEnd}>
          <Button variant="secondary" onClick={() => state.openAddItem(null)}>
            <IconPlus size="sm" />
            <span>{t('menuBoard.addItem')}</span>
          </Button>
          <Button variant="secondary" onClick={state.openAddColumn}>
            <IconPlus size="sm" />
            <span>{t('menuBoard.addColumn')}</span>
          </Button>
          {state.library.available ? (
            <LibraryOpenButton onOpen={state.library.openLibrary} />
          ) : null}
        </div>
      </div>
    </>
  );
}
