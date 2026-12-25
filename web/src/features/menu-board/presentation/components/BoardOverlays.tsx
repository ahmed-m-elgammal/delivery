'use client';

import { ConfirmSheet } from '@/components/ui/ConfirmSheet';
import { useI18n } from '@/i18n';
import { itemName, localName, type MenuItem } from '@/features/menu/domain/menu';
import { moveTargets } from '../../domain/board';
import type { MenuBoardState } from '../useMenuBoard';
import { CardActions } from './CardActions';
import { ItemSheet } from './ItemSheet';
import { MoveDialog } from './MoveDialog';
import { PricesSheet } from './PricesSheet';

/**
 * Everything the grid opens over itself: one item's sheet, the price list, the
 * actions menu, the move dialog and the two confirmations. Kept apart from the
 * grid so the screen itself stays a screen.
 */
export function BoardOverlays({
  state,
  actionsFor,
  onCloseActions,
}: {
  state: MenuBoardState;
  actionsFor: MenuItem | null;
  onCloseActions: () => void;
}) {
  const { t, locale } = useI18n();
  const counts = Object.fromEntries(
    state.grid.columns
      .filter((column) => column.categoryId !== null)
      .map((column) => [column.categoryId as string, column.items.length]),
  );

  return (
    <>
      {state.priceDrafts ? (
        <PricesSheet
          items={[...state.grid.columns.flatMap((column) => column.items), ...state.grid.loose]}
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
          library={state.library}
          sheet={state.sheet}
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
            onCloseActions();
          }}
          onEdit={() => {
            state.openSheet(actionsFor);
            onCloseActions();
          }}
          onRemove={() => {
            state.askArchive(actionsFor);
            onCloseActions();
          }}
          onClose={onCloseActions}
        />
      ) : null}

      {state.moveDialog ? (
        <MoveDialog
          item={state.moveDialog.item}
          categories={state.categories}
          targets={moveTargets(state.moveDialog.item, state.categories)}
          counts={counts}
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
    </>
  );
}
