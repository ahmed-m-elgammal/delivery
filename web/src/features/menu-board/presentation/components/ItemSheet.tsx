'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { hasSizes, itemName, variantLabel } from '@/features/menu/domain/menu';
import type { SheetState } from '../useMenuBoard';
import type { SheetDraft } from '../../domain/itemSheet';
import { OptionsSection } from './OptionsSection';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/**
 * What a drag cannot say: the two names, the preparation switch, a price per
 * size, and the way off the menu. One Send, because the database takes one
 * pending row per item and the server applies every key it is given.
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
}) {
  const { t, locale } = useI18n();
  const name = itemName(sheet.item, locale);
  const problem = sheet.problem;
  const blocked = busy || pending;
  return (
    <Sheet open title={t('menuBoard.sheetTitle', { item: name })} onClose={onClose}>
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
        {sheet.item.variants.map((variant) => (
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
      {pending ? <p className={styles.hintSoft}>{t('details.alreadyPending')}</p> : null}
      <OptionsSection item={sheet.item} pending={pending} onQueued={onQueued} />
      {problem ? (
        <p className={styles.sheetProblem} role="alert">
          {t(problem === 'blankName' ? 'menuBoard.problemName' : problem === 'badPrice' ? 'menuBoard.problemPrice' : 'menuBoard.problemNoChange')}
        </p>
      ) : null}
      <div className={styles.sheetActions}>
        <Button onClick={onSend} disabled={blocked}>
          {busy ? t('menuBoard.sending') : t('details.send')}
        </Button>
        <Button variant="secondary" onClick={onClose} disabled={busy}>
          {t('details.cancel')}
        </Button>
        <Button variant="ghost" onClick={onRemove} disabled={blocked}>
          {t('details.remove')}
        </Button>
      </div>
    </Sheet>
  );
}
