'use client';

import { useRef, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { ConfirmSheet } from '@/components/ui/ConfirmSheet';
import { EmptyState } from '@/components/ui/EmptyState';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { itemName, localName, type MenuItem } from '@/features/menu/domain/menu';
import { isDropTarget, moveTargets } from '../../domain/board';
import { priceChangesText } from '../../domain/boardCounts';
import type { MenuBoardState } from '../useMenuBoard';
import { BoardSection } from './BoardSection';
import { CardActions } from './CardActions';
import { ItemSheet } from './ItemSheet';
import { MoveDialog } from './MoveDialog';
import { PricesSheet } from './PricesSheet';
import styles from './board.module.css';

/**
 * The menu as a board: one section per category, items as cards, a drag that
 * asks before it sends. Nothing on this screen writes a live row: a move, a
 * rename and a removal are pending item_edits rows an admin approves, so after
 * a queued move the card stays where customers still see it and carries the
 * waiting pill.
 */
export function MenuBoardView({ state, vendorId }: { state: MenuBoardState; vendorId: string | null }) {
  const { t, locale } = useI18n();
  const [actionsFor, setActionsFor] = useState<MenuItem | null>(null);
  const dragging = state.drag;
  const ghost = useRef<HTMLDivElement | null>(null);
  const draggedName = dragging ? itemName(dragging.item, locale) : '';
  const outcome = state.outcome;
  // keep the whole carried card on screen: an edge drop must not push it out
  const EDGE = 8;
  const ghostWidth = ghost.current?.offsetWidth ?? 0;
  const ghostHeight = ghost.current?.offsetHeight ?? 0;
  const clamp = (value: number, limit: number) =>
    Math.min(Math.max(value, EDGE), Math.max(EDGE, limit - EDGE));
  const ghostX = dragging && typeof window !== 'undefined' ? clamp(dragging.x, window.innerWidth - ghostWidth) : 0;
  const ghostY =
    dragging && typeof window !== 'undefined' ? clamp(dragging.y - 56, window.innerHeight - ghostHeight) : 0;

  const liveText = dragging
    ? t('menuBoard.dragStarted', { item: draggedName })
    : outcome?.kind === 'queuedMove'
        ? t('menuBoard.queued', { item: itemName(outcome.item, locale), category: localName(outcome.to.nameAr, outcome.to.nameEn, locale) })
        : outcome?.kind === 'queuedChange'
          ? t('menuBoard.queuedChange', { item: itemName(outcome.item, locale) })
          : '';

  const alert =
    outcome?.kind === 'failed'
      ? {
          text: t('menuBoard.failed', {
            item: itemName(outcome.item, locale),
            from: outcome.from ? localName(outcome.from.nameAr, outcome.from.nameEn, locale) : '',
          }),
          retry: true,
        }
      : outcome?.kind === 'notAllowed'
        ? { text: t('menuBoard.notAllowed'), retry: false }
        : outcome?.kind === 'alreadyPending'
          ? { text: t('details.alreadyPending'), retry: false }
          : null;

  const card = {
    pendingLabel: (item: MenuItem) => pendingLabel(item),
    onOpen: state.openSheet,
    onActions: (item: MenuItem) => setActionsFor(item),
    onPress: state.startPress,
    onMove: state.pressMove,
    onEnd: state.pressEnd,
  };

  function pendingLabel(item: MenuItem): string | null {
    if (!item.pendingEdit) return null;
    const target = item.pendingCategoryId
      ? state.categories.find((category) => category.id === item.pendingCategoryId)
      : undefined;
    return target
      ? t('menuBoard.pendingMove', { category: localName(target.nameAr, target.nameEn, locale) })
      : t('menuBoard.pending');
  }

  return (
    <div className={styles.page}>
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
        <Button variant="secondary" onClick={state.openPrices}>
          {t('menuBoard.openPrices')}
        </Button>
      </div>
      {state.query.trim() !== '' ? <p className={styles.hintSoft}>{t('menuBoard.searchBlocksDrag')}</p> : null}

      <p className={styles.srOnly} aria-live="polite" role="status">
        {liveText}
      </p>

      {outcome?.kind === 'nothing' ? (
        <div className={styles.notice} role="status" aria-live="polite">
          <span>{t('menuBoard.nothingMoved')}</span>
          <Button variant="ghost" onClick={state.dismissOutcome}>
            {t('menuBoard.dismiss')}
          </Button>
        </div>
      ) : null}

      {outcome?.kind === 'queuedPrices' ? (
        <div className={styles.notice} role="status" aria-live="polite">
          <span>
            {outcome.failed
              ? t('menuBoard.pricesQueuedFailed')
              : priceChangesText(t, locale, outcome.count)}
          </span>
          <Button variant="ghost" onClick={state.dismissOutcome}>
            {t('menuBoard.dismiss')}
          </Button>
        </div>
      ) : null}

      {alert ? (
        <div className={styles.alert} role="alert">
          <span>{alert.text}</span>
          {alert.retry ? (
            <Button variant="secondary" onClick={state.dismissOutcome}>
              {t('menuBoard.tryAgain')}
            </Button>
          ) : null}
        </div>
      ) : null}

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
        <div className={`${styles.board} ${dragging ? styles.boardDragging : ''}`}>
          {state.layout.columns.map((column) => {
            const target = dragging ? isDropTarget(dragging.item, column.category.id, state.categories) : false;
            return (
              <BoardSection
                key={column.category.id}
                category={column.category}
                items={column.items}
                moreCount={state.more[column.category.id] ?? 0}
                dropTarget={target}
                dropLabel={
                  target && dragging?.over?.kind === 'section' && dragging.over.categoryId === column.category.id
                    ? t('menuBoard.dropLabel', { category: localName(column.category.nameAr, column.category.nameEn, locale) })
                    : null
                }
                draggingId={dragging?.item.id ?? null}
                onShowMore={() => void state.showMore(column.category.id)}
                card={card}
              />
            );
          })}
          {state.layout.loose.length > 0 ? (
            <BoardSection
              category={null}
              items={state.layout.loose}
              moreCount={0}
              dropTarget={false}
              dropLabel={null}
              draggingId={dragging?.item.id ?? null}
              onShowMore={() => undefined}
              card={card}
            />
          ) : null}
          {state.layout.columns.length === 0 && state.layout.loose.length === 0 ? (
            <EmptyState title={t('menu.noItemsTitle')} hint={t('menu.noItemsHint')} />
          ) : null}
        </div>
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
            {/* The chips are the guaranteed drop target: a section twelve rows
                down is one tap away in the thumb zone, whatever the list does
                under the finger. Each chip carries the same data-drop-category
                a section does, so the release resolves the same way. */}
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

      {state.priceDrafts ? (
        <PricesSheet
          items={state.layout.columns.flatMap((column) => column.items)}
          drafts={state.priceDrafts}
          count={state.priceCount}
          problem={state.priceProblem}
          busy={state.busy}
          onChange={state.setPrice}
          onSend={state.sendPrices}
          onClose={state.closePrices}
        />
      ) : null}

      {state.sheet ? (
        <ItemSheet
          sheet={state.sheet}
          vendorId={vendorId}
          busy={state.busy}
          pending={state.sheet.item.pendingEdit}
          onEdit={state.editSheet}
          onSend={state.submitSheet}
          onRemove={state.askArchive.bind(null, state.sheet.item)}
          onClose={state.closeSheet}
          onQueued={state.reload}
        />
      ) : null}

      {actionsFor ? (
        <CardActions
          item={actionsFor}
          onMove={() => {
            state.openMoveDialog(actionsFor);
            setActionsFor(null);
          }}
          onEdit={() => {
            state.openSheet(actionsFor);
            setActionsFor(null);
          }}
          onRemove={() => {
            state.askArchive(actionsFor);
            setActionsFor(null);
          }}
          onClose={() => setActionsFor(null)}
        />
      ) : null}

      {state.moveDialog ? (
        <MoveDialog
          item={state.moveDialog.item}
          categories={state.categories}
          targets={moveTargets(state.moveDialog.item, state.categories)}
          counts={Object.fromEntries(state.layout.columns.map((column) => [column.category.id, column.items.length]))}
          choice={state.moveDialog.choice}
          onChoose={state.chooseMove}
          onConfirm={() => {
            const dialog = state.moveDialog;
            if (!dialog) return;
            const to = state.categories.find((category) => category.id === dialog.choice);
            if (to) state.askMove(dialog.item, to);
          }}
          onClose={state.closeMoveDialog}
        />
      ) : null}

      <ConfirmSheet
        open={state.confirm?.decision.kind === 'move'}
        title={
          state.confirm?.decision.kind === 'move'
            ? t('menuBoard.moveTitle', {
                item: itemName(state.confirm.decision.item, locale),
                category: localName(state.confirm.decision.to.nameAr, state.confirm.decision.to.nameEn, locale),
              })
            : ''
        }
        body={
          state.confirm?.decision.kind === 'move'
            ? t('menuBoard.moveBody', {
                from: (() => {
                  const item = state.confirm.decision.item;
                  const from = state.categories.find((category) => category.id === item.categoryId);
                  return from ? localName(from.nameAr, from.nameEn, locale) : t('menuBoard.noSection');
                })(),
              })
            : ''
        }
        confirmLabel={state.busy ? t('menuBoard.sending') : t('menuBoard.moveConfirm')}
        cancelLabel={t('details.cancel')}
        confirmTone="primary"
        busy={state.busy}
        onConfirm={state.confirmSend}
        onCancel={state.dismissConfirm}
      />

      <ConfirmSheet
        open={state.confirm?.decision.kind === 'archive'}
        title={
          state.confirm?.decision.kind === 'archive'
            ? t('details.removeTitle', { item: itemName(state.confirm.decision.item, locale) })
            : ''
        }
        body={t('details.removeBody')}
        confirmLabel={state.busy ? t('menuBoard.sending') : t('details.removeConfirm')}
        cancelLabel={t('details.cancel')}
        busy={state.busy}
        onConfirm={state.confirmSend}
        onCancel={state.dismissConfirm}
      />
    </div>
  );
}
