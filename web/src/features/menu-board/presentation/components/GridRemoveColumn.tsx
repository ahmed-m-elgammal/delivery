'use client';

// Removing a section. It is a queued change like a rename: the vendor asks, an
// admin approves, and only then does the column go. A section that still holds
// items cannot be removed at all - the door refuses it with the count and the
// approval checks again - so this sheet states the rule and, when the section is
// not empty, says how many items have to leave first.
import { ConfirmSheet } from '@/components/ui/ConfirmSheet';
import { useI18n } from '@/i18n';
import { countNoun } from '@/features/admin-ops/domain/counts-copy';
import { localName } from '@/features/menu/domain/menu';
import { columnByKey } from '../../domain/grid';
import type { MenuBoardState } from '../useMenuBoard';

export function GridRemoveColumn({ state }: { state: MenuBoardState }) {
  const { t, locale } = useI18n();
  const column = columnByKey(state.grid, state.removeColumn.columnKey);
  const name = column ? localName(column.nameAr, column.nameEn, locale) : '';
  const shown = column ? column.items.length : 0;
  // The server's count wins once it has refused: it is the number the vendor has
  // to deal with, and the grid can be showing fewer rows than the section holds.
  const count = state.removeItemCount > 0 ? state.removeItemCount : shown;
  const blocked = count > 0 || (column?.more ?? 0) > 0;
  const problem =
    state.removeColumnProblem === 'notAllowed'
      ? t('menuBoard.removeColumnNotAllowed')
      : state.removeColumnProblem === 'alreadyPending'
        ? t('menuBoard.removeColumnPending')
        : state.removeColumnProblem === 'gone'
          ? t('menuBoard.removeColumnGone')
          : state.removeColumnProblem === 'failed'
            ? t('menuBoard.removeColumnFailed')
            : null;
  const body = [
    blocked
      ? count > 0
        ? t('menuBoard.removeColumnHasItems', { items: countNoun(t, locale, count, 'item') })
        : t('menuBoard.removeColumnHasItemsMore')
      : t('menuBoard.removeColumnBody'),
    problem,
  ]
    .filter((part): part is string => part !== null && part !== '')
    .join(' ');

  return (
    <ConfirmSheet
      open={state.removeColumn.open}
      title={t('menuBoard.removeColumnTitle', { category: name })}
      body={body}
      confirmLabel={state.removeColumnBusy ? t('menuBoard.sending') : t('menuBoard.removeColumnSend')}
      cancelLabel={t('details.cancel')}
      confirmTone="primary"
      confirmDisabled={blocked}
      busy={state.removeColumnBusy}
      onConfirm={state.submitRemoveColumn}
      onCancel={state.closeRemoveColumn}
    />
  );
}
