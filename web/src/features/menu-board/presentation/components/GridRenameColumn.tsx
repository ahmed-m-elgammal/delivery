'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { localName } from '@/features/menu/domain/menu';
import { columnByKey } from '../../domain/grid';
import type { MenuBoardState } from '../useMenuBoard';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/**
 * Renaming a catalog. It is a queued change like every other menu edit: the
 * vendor proposes a name, an admin approves it, and only then do customers see
 * it (0320). The form opens on the names the catalog has now, in both languages,
 * because a rename is usually one word of one of them.
 */
export function GridRenameColumn({ state }: { state: MenuBoardState }) {
  const { t, locale } = useI18n();
  const column = columnByKey(state.grid, state.rename.columnKey);
  const current = column ? localName(column.nameAr, column.nameEn, locale) : '';
  const problem =
    state.renameProblem === 'nameMissing'
      ? t('menuBoard.nameMissing')
      : state.renameProblem === 'alreadyPending'
        ? t('menuBoard.renamePending')
        : state.renameProblem === 'nameTaken'
          ? t('menuBoard.renameTaken')
          : state.renameProblem === null
            ? null
            : t('menuBoard.renameFailed');

  return (
    <Sheet
      open={state.rename.open}
      title={t('menuBoard.renameTitle', { category: current })}
      onClose={state.closeRename}
    >
      <div className={styles.formGrid}>
        <p className={styles.formHint}>{t('menuBoard.renameHint')}</p>
        <div className={styles.formRow}>
          <div className={styles.formField}>
            <TextField
              label={t('details.nameAr')}
              value={state.renameForm.nameAr}
              error={problem}
              onChange={(event) => state.editRename((form) => ({ ...form, nameAr: event.target.value }))}
            />
          </div>
          <div className={styles.formField}>
            <TextField
              label={t('details.nameEn')}
              value={state.renameForm.nameEn}
              onChange={(event) => state.editRename((form) => ({ ...form, nameEn: event.target.value }))}
            />
          </div>
        </div>
        <div className={styles.formActions}>
          <Button onClick={state.submitRename} disabled={state.renameBusy}>
            {state.renameBusy ? t('menuBoard.sending') : t('menuBoard.renameSend')}
          </Button>
          <Button variant="secondary" onClick={state.closeRename}>
            {t('details.cancel')}
          </Button>
        </div>
      </div>
    </Sheet>
  );
}
