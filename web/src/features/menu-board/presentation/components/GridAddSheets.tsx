'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { localName } from '@/features/menu/domain/menu';
import { columnByKey } from '../../domain/grid';
import type { MenuBoardState } from '../useMenuBoard';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/**
 * Adding one item into a catalog without leaving the grid. The item is queued
 * for admin approval exactly as an imported row is - the screen says so - and
 * the form asks for what the import asks for: a name in either language, the
 * catalog, and one price. A picture is set afterwards, on the item itself.
 */
export function GridAddItem({ state }: { state: MenuBoardState }) {
  const { t, locale } = useI18n();
  const columns = state.grid.columns;
  const chosen = columnByKey(state.grid, state.addItem.columnKey);
  const nameProblem = state.newItemProblem === 'nameMissing' ? t('menuBoard.nameMissing') : null;
  const priceProblem = state.newItemProblem === 'priceBad' ? t('menuBoard.priceBad') : null;
  const kiloProblem = state.newItemProblem === 'kiloPriceBad' ? t('menuBoard.kiloPriceBad') : null;
  const amountsProblem =
    state.newItemProblem === 'amountsMissing'
      ? t('menuBoard.amountsMissing')
      : state.newItemProblem === 'amountsBad'
        ? t('menuBoard.amountsBad')
        : null;
  const weighed = state.newItem.soldByWeight === true;

  return (
    <Sheet open={state.addItem.open} title={t('menuBoard.addItemTitle')} onClose={state.closeAddItem}>
      <div className={styles.formGrid}>
        <p className={styles.formHint}>{t('menuBoard.addItemHint')}</p>
        {columns.length === 0 ? (
          <p className={styles.formHint}>{t('menuBoard.addItemNeedsColumn')}</p>
        ) : (
          <label className={styles.selectField}>
            <span>{t('details.category')}</span>
            <select
              className={styles.select}
              value={state.addItem.columnKey ?? ''}
              onChange={(event) => state.chooseItemColumn(event.target.value)}
            >
              {columns.map((column) => (
                <option key={column.key} value={column.key}>
                  {localName(column.nameAr, column.nameEn, locale)}
                </option>
              ))}
            </select>
          </label>
        )}
        <div className={styles.formRow}>
          <div className={styles.formField}>
            <TextField
              label={t('details.nameAr')}
              value={state.newItem.nameAr}
              error={nameProblem}
              onChange={(event) => state.editNewItem((form) => ({ ...form, nameAr: event.target.value }))}
            />
          </div>
          <div className={styles.formField}>
            <TextField
              label={t('details.nameEn')}
              value={state.newItem.nameEn}
              onChange={(event) => state.editNewItem((form) => ({ ...form, nameEn: event.target.value }))}
            />
          </div>
        </div>
        {/* a supermarket sells some things by the kilo (rules-v1 section 10):
            the piece price is then the wrong question, so it is replaced by the
            kilo price and the amounts the shop sells in */}
        <Toggle
          checked={weighed}
          label={t('menuBoard.weightLabel')}
          hint={t('menuBoard.weightHint')}
          onChange={() =>
            state.editNewItem((form) => ({ ...form, soldByWeight: !form.soldByWeight }))
          }
        />
        {weighed ? (
          <div className={styles.formRow}>
            <div className={styles.formField}>
              <TextField
                label={t('menuBoard.kiloPriceLabel')}
                inputMode="decimal"
                value={state.newItem.pricePerKilo}
                error={kiloProblem}
                onChange={(event) =>
                  state.editNewItem((form) => ({ ...form, pricePerKilo: event.target.value }))
                }
              />
            </div>
            <div className={styles.formField}>
              <TextField
                label={t('menuBoard.amountsLabel')}
                value={state.newItem.amountsGrams}
                error={amountsProblem}
                onChange={(event) =>
                  state.editNewItem((form) => ({ ...form, amountsGrams: event.target.value }))
                }
              />
              <p className={styles.formHint}>{t('menuBoard.amountsHint')}</p>
            </div>
          </div>
        ) : (
          <TextField
            label={t('menuBoard.priceLabel')}
            inputMode="decimal"
            value={state.newItem.price}
            error={priceProblem}
            onChange={(event) => state.editNewItem((form) => ({ ...form, price: event.target.value }))}
          />
        )}
        <div className={styles.formActions}>
          <Button onClick={state.submitNewItem} disabled={state.addBusy || columns.length === 0}>
            {state.addBusy ? t('menuBoard.sending') : t('menuBoard.addItemSend')}
          </Button>
          <Button variant="secondary" onClick={state.closeAddItem}>
            {t('details.cancel')}
          </Button>
        </div>
        {chosen === null ? null : <p className={styles.formHint}>{t('menuBoard.addItemApproval')}</p>}
      </div>
    </Sheet>
  );
}

/**
 * Adding a catalog. There is no row to write: a vendor cannot create a category
 * (categories is select-only for them, 0022), and a section appears when an
 * admin approves an item whose proposal names it (0032). So the column is kept
 * in this browser until its first item is approved, and the form says so.
 */
export function GridAddColumn({ state }: { state: MenuBoardState }) {
  const { t } = useI18n();
  const problem =
    state.newColumnProblem === 'nameMissing'
      ? t('menuBoard.nameMissing')
      : state.newColumnProblem === 'duplicate'
        ? t('menuBoard.columnExists')
        : null;

  return (
    <Sheet open={state.addColumnOpen} title={t('menuBoard.addColumnTitle')} onClose={state.closeAddColumn}>
      <div className={styles.formGrid}>
        <p className={styles.formHint}>{t('menuBoard.addColumnHint')}</p>
        <div className={styles.formRow}>
          <div className={styles.formField}>
            <TextField
              label={t('details.nameAr')}
              value={state.newColumn.nameAr}
              error={problem}
              onChange={(event) => state.editNewColumn((form) => ({ ...form, nameAr: event.target.value }))}
            />
          </div>
          <div className={styles.formField}>
            <TextField
              label={t('details.nameEn')}
              value={state.newColumn.nameEn}
              onChange={(event) => state.editNewColumn((form) => ({ ...form, nameEn: event.target.value }))}
            />
          </div>
        </div>
        <div className={styles.formActions}>
          <Button onClick={state.submitNewColumn}>{t('menuBoard.addColumnSend')}</Button>
          <Button variant="secondary" onClick={state.closeAddColumn}>
            {t('details.cancel')}
          </Button>
        </div>
        <p className={styles.formHint}>{t('menuBoard.addColumnNote')}</p>
      </div>
    </Sheet>
  );
}
