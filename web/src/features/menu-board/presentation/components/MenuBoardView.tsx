'use client';

import { useRef, useState } from 'react';
import { InsightCard, InsightLead } from '@/components/insight/Insight';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { itemName, localName, type MenuItem } from '@/features/menu/domain/menu';
import { menuLead } from '../../../menu/presentation/plain-menu';
import { isDropTarget } from '../../domain/board';
import type { MenuBoardState } from '../useMenuBoard';
import { MenuActionsBar } from '../../../menu/presentation/components/MenuActionsBar';
import { LibraryOpenButton, LibrarySheet } from '@/features/item-library/presentation/components/LibrarySheet';
import { BoardNotices } from './BoardNotices';
import { BoardOverlays } from './BoardOverlays';
import { GridAddColumn, GridAddItem } from './GridAddSheets';
import { GridRemoveColumn } from './GridRemoveColumn';
import { GridRenameColumn } from './GridRenameColumn';
import { MenuGridView } from './MenuGridView';
import styles from './board.module.css';

/**
 * The vendor's menu as a grid: one column per catalog, its items as rows, add
 * item and add column at the end of the columns, and a click on a column opens
 * it alone. Nothing on this screen writes a live row - a new item, a move, a
 * rename and a removal are pending item_edits rows an admin approves - so a
 * queued row shows in its column marked as waiting.
 */
export function MenuBoardView({ state }: { state: MenuBoardState }) {
  const { t, locale } = useI18n();
  const [actionsFor, setActionsFor] = useState<MenuItem | null>(null);
  const dragging = state.drag;
  const ghost = useRef<HTMLDivElement | null>(null);
  const draggedName = dragging ? itemName(dragging.item, locale) : '';
  // keep the whole carried card on screen: an edge drop must not push it out
  const EDGE = 8;
  const ghostWidth = ghost.current?.offsetWidth ?? 0;
  const ghostHeight = ghost.current?.offsetHeight ?? 0;
  const clamp = (value: number, limit: number) =>
    Math.min(Math.max(value, EDGE), Math.max(EDGE, limit - EDGE));
  const ghostX =
    dragging && typeof window !== 'undefined' ? clamp(dragging.x, window.innerWidth - ghostWidth) : 0;
  const ghostY =
    dragging && typeof window !== 'undefined' ? clamp(dragging.y - 56, window.innerHeight - ghostHeight) : 0;

  function pendingLabel(item: MenuItem): string | null {
    if (!item.pendingEdit) return null;
    const target = item.pendingCategoryId
      ? state.categories.find((category) => category.id === item.pendingCategoryId)
      : undefined;
    return target
      ? t('menuBoard.pendingMove', { category: localName(target.nameAr, target.nameEn, locale) })
      : t('menuBoard.pending');
  }

  // The count comes from what the server said each catalog holds, not from the
  // rows on screen: a catalog with more than 50 items only loads 50 of them, and
  // a count of the loaded rows would understate the menu. While a search is on,
  // the count is the rows the search found, because that is what is on screen.
  const searching = state.query.trim() !== '';
  const truncated = !searching && state.grid.columns.some((column) => column.more > 0);
  const loaded = [...state.grid.columns.flatMap((column) => column.items), ...state.grid.loose];
  const shown = searching
    ? loaded.length
    : state.grid.columns.reduce((total, column) => total + column.items.length + column.more, 0) +
      state.grid.loose.length;
  const lead = menuLead(
    { shown, soldOut: loaded.filter((item) => !item.available).length, truncated },
    {
      count: (value: number) => formatCount(value, locale),
      countNoun: (value: number, noun: 'item') => countNoun(t, locale, value, noun),
    },
  );

  const card = {
    pendingLabel,
    onOpen: state.openSheet,
    onActions: (item: MenuItem) => setActionsFor(item),
    onPress: state.startPress,
    onMove: state.pressMove,
    onEnd: state.pressEnd,
  };

  return (
    <div className={styles.page}>
      <InsightCard title={t('vendor.plain.menu.summaryTitle')}>
        <InsightLead lead={t(lead.key, lead.vars)} means={t('vendor.plain.menu.means')} />
      </InsightCard>
      <p className={`${styles.hint} ${styles.hintMouse}`}>{t('menuBoard.hint')}</p>
      <p className={`${styles.hint} ${styles.hintTouch}`}>{t('menuBoard.hintTouch')}</p>
      <div className={styles.searchRow}>
        <div className={styles.search}>
          <TextField
            label={t('menu.searchLabel')}
            placeholder={t('menu.searchPlaceholder')}
            type="search"
            value={state.query}
            onChange={(event) => state.setQuery(event.target.value)}
          />
        </div>
        <MenuActionsBar onPrices={state.openPrices} />
      </div>
      {/* The library sits at the top of the board and again beside the add
          button at the end of the columns: a shop adding an item either types
          it or takes one that already exists, and on a phone the end of the
          columns is a sideways scroll away. */}
      {/* offered only where the database has the library (probe); a dashboard
          deployed ahead of its migrations must not show a door onto an error */}
      {state.library.available ? (
        <div className={styles.libraryRow}>
          <LibraryOpenButton onOpen={state.library.openLibrary} />
        </div>
      ) : null}
      {state.query.trim() !== '' ? <p className={styles.hintSoft}>{t('menuBoard.searchBlocksDrag')}</p> : null}

      <BoardNotices state={state} />

      {state.status === 'error' ? (
        <>
          <EmptyState title={t('menu.loadFailedTitle')} hint={t('menu.loadFailedHint')} />
          <div className={styles.retryRow}>
            <Button variant="secondary" onClick={state.reload}>
              {t('menu.retry')}
            </Button>
          </div>
        </>
      ) : state.status === 'loading' ? (
        <EmptyState title={t('menu.loading')} />
      ) : (
        <MenuGridView state={state} card={card} />
      )}

      {dragging ? (
        <>
          <div
            ref={ghost}
            className={styles.ghost}
            style={{ transform: `translate3d(${ghostX}px, ${ghostY}px, 0)` }}
            aria-hidden="true"
          >
            {draggedName}
          </div>
          <div className={styles.dragBar}>
            {/* The chips are the guaranteed drop target: a column twelve rows
                down is one tap away in the thumb zone, whatever the grid does
                under the finger. Each chip carries the same data-drop-category
                a column does, so the release resolves the same way. */}
            <div className={styles.chipRow} role="group" aria-label={t('menuBoard.dropChips')}>
              {state.categories
                .filter((category) => isDropTarget(dragging.item, category.id, state.categories))
                .map((category) => (
                  <span
                    key={category.id}
                    data-drop-category={category.id}
                    className={`${styles.chip} ${
                      dragging.over?.kind === 'section' && dragging.over.categoryId === category.id
                        ? styles.chipOver
                        : ''
                    }`}
                  >
                    {localName(category.nameAr, category.nameEn, locale)}
                  </span>
                ))}
            </div>
            <div className={styles.dragLine}>
              <span>{t('menuBoard.dragBar', { item: draggedName })}</span>
              <Button variant="secondary" onClick={state.cancelDrag}>
                {t('details.cancel')}
              </Button>
            </div>
          </div>
        </>
      ) : null}

      <BoardOverlays state={state} actionsFor={actionsFor} onCloseActions={() => setActionsFor(null)} />
      {state.library.open ? <LibrarySheet state={state.library} /> : null}
      <GridAddItem state={state} />
      <GridAddColumn state={state} />
      <GridRenameColumn state={state} />
      <GridRemoveColumn state={state} />
    </div>
  );
}
