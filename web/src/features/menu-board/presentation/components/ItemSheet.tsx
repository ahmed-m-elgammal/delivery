'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { ConfirmSheet } from '@/components/ui/ConfirmSheet';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { hasSizes, itemName, variantLabel } from '@/features/menu/domain/menu';
import type { ItemLibraryState } from '@/features/item-library/presentation/useItemLibrary';
import type { SheetState } from '../useBoardEditing';
import type { SheetDraft } from '../../domain/itemSheet';
import { ItemPhotoField } from './ItemPhotoField';
import { OptionsSection } from './OptionsSection';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/**
 * What a drag cannot say: the item's own picture, the two names, the preparation
 * switch, a price per size, and the way off the menu. One Send for the text,
 * because the database takes one pending row per item and the server applies
 * every key it is given; a picture is its own proposal, queued the moment it is
 * picked.
 */
export function ItemSheet({
  sheet,
  busy,
  pending,
  onEdit,
  onSend,
  onRemove,
  onClose,
  onQueued,
  library,
}: {
  sheet: SheetState;
  busy: boolean;
  /** The database keeps one pending row per item: a second ask is refused. */
  pending: boolean;
  onEdit: (change: (draft: SheetDraft) => SheetDraft) => void;
  onSend: () => void;
  onRemove: () => void;
  onClose: () => void;
  /** The board re-reads the item after its choices were queued. */
  onQueued: () => void;
  /** The library, so an item can take its picture from one (0337). */
  library: ItemLibraryState;
}) {
  const { t, locale } = useI18n();
  const name = itemName(sheet.item, locale);
  // choices typed but not sent: closing the sheet would drop them, so it asks
  const [dirty, setDirty] = useState(false);
  // the choices were queued from this sheet: the item is pending from now, even
  // before the board's re-read comes back, or Send would contradict the notice
  const [queued, setQueued] = useState(false);
  const [askLeave, setAskLeave] = useState(false);
  const requestClose = () => (dirty ? setAskLeave(true) : onClose());
  const isPending = pending || queued;
  const problem = sheet.problem;
  const blocked = busy || isPending;
  return (
    <Sheet open title={t('menuBoard.sheetTitle', { item: name })} onClose={requestClose}>
      <ItemPhotoField item={sheet.item} onSaved={onQueued} library={library} />
      <div className={styles.sheetFields}>
        <TextField
          label={t('details.nameAr')}
          dir="rtl"
          value={sheet.draft.nameAr}
          onChange={(event) => onEdit((draft) => ({ ...draft, nameAr: event.target.value }))}
        />
        <TextField
          label={t('details.nameEn')}
          dir="ltr"
          value={sheet.draft.nameEn}
          onChange={(event) => onEdit((draft) => ({ ...draft, nameEn: event.target.value }))}
        />
        {/* a supermarket sells some things by the kilo (rules-v1 section 10):
            the kilo price and the amounts replace the price of a bag */}
        <Toggle
          checked={sheet.draft.soldByWeight}
          label={t('menuBoard.weightLabel')}
          hint={t('menuBoard.weightHint')}
          onChange={() => onEdit((draft) => ({ ...draft, soldByWeight: !draft.soldByWeight }))}
        />
        {sheet.draft.soldByWeight ? (
          <>
            <TextField
              label={`${t('menuBoard.kiloPriceLabel')} (${t('common.egp')})`}
              inputMode="decimal"
              dir="ltr"
              value={sheet.draft.pricePerKilo}
              error={problem === 'kiloPriceBad' ? t('menuBoard.kiloPriceBad') : null}
              onChange={(event) => onEdit((draft) => ({ ...draft, pricePerKilo: event.target.value }))}
            />
            <TextField
              label={t('menuBoard.amountsLabel')}
              dir="ltr"
              value={sheet.draft.amountsGrams}
              error={
                problem === 'amountsMissing'
                  ? t('menuBoard.amountsMissing')
                  : problem === 'amountsBad'
                    ? t('menuBoard.amountsBad')
                    : null
              }
              onChange={(event) => onEdit((draft) => ({ ...draft, amountsGrams: event.target.value }))}
            />
            <p className={styles.formHint}>{t('menuBoard.amountsHint')}</p>
          </>
        ) : null}
        {sheet.draft.soldByWeight ? null : sheet.item.variants.map((variant) => (
          <TextField
            key={variant.id}
            label={`${hasSizes(sheet.item) ? variantLabel(variant, locale) : t('menuBoard.priceLabel')} (${t('common.egp')})`}
            inputMode="decimal"
            dir="ltr"
            value={sheet.draft.prices[variant.id] ?? ''}
            onChange={(event) =>
              onEdit((draft) => ({
                ...draft,
                prices: { ...draft.prices, [variant.id]: event.target.value },
              }))
            }
          />
        ))}
        <Toggle
          checked={sheet.draft.needsPreparation}
          label={t('details.prep')}
          hint={t(sheet.draft.needsPreparation ? 'details.prepHintOn' : 'details.prepHintOff')}
          onChange={() => onEdit((draft) => ({ ...draft, needsPreparation: !draft.needsPreparation }))}
        />
      </div>
      {isPending ? <p className={styles.hintSoft}>{t('details.alreadyPending')}</p> : null}
      <OptionsSection
        item={sheet.item}
        pending={isPending}
        onQueued={() => {
          setQueued(true);
          onQueued();
        }}
        onDirtyChange={setDirty}
      />
      {problem ? (
        <p className={styles.sheetProblem} role="alert">
          {t(problem === 'blankName' ? 'menuBoard.problemName' : problem === 'badPrice' ? 'menuBoard.problemPrice' : 'menuBoard.problemNoChange')}
        </p>
      ) : null}
      <div className={styles.sheetActions}>
        <Button onClick={onSend} disabled={blocked}>
          {busy ? t('menuBoard.sending') : t('details.send')}
        </Button>
        <Button variant="secondary" onClick={requestClose} disabled={busy}>
          {t('details.cancel')}
        </Button>
        <Button variant="ghost" onClick={onRemove} disabled={blocked}>
          {t('details.remove')}
        </Button>
      </div>
      <ConfirmSheet
        open={askLeave}
        title={t('opt.leaveTitle')}
        body={t('opt.leaveBody')}
        confirmLabel={t('opt.leaveConfirm')}
        cancelLabel={t('opt.keepEditing')}
        confirmTone="danger"
        onConfirm={onClose}
        onCancel={() => setAskLeave(false)}
      />
    </Sheet>
  );
}
