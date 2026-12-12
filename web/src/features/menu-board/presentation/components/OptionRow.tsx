'use client';

import { memo } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import type { OptionDraft } from '../../domain/optionDrafts';
import styles from './options.module.css';

/**
 * One option in a group: its two names, the add-on it costs, a handle to drag
 * it into another place, the switch that takes it off the menu without deleting
 * it, and the way to remove it. Nothing else: the order of the array is the
 * sort_order a customer sees (0168 numbers the rows in the order they arrive),
 * and the handle is the one control that changes it.
 *
 * Memoised on its own values: a group with eight options redraws the row being
 * typed in, not all eight. That is why the problems arrive as two sentences
 * rather than the whole state object.
 */
export const OptionRow = memo(function OptionRow({
  groupKey,
  option,
  nameProblem,
  priceProblem,
  locked,
  changeOption,
  reorderOption,
  removeOption,
}: {
  groupKey: string;
  option: OptionDraft;
  nameProblem?: string;
  priceProblem?: string;
  /** A change is already waiting for this item, so the form cannot send. */
  locked?: boolean;
  changeOption: (groupKey: string, optionKey: string, change: (draft: OptionDraft) => OptionDraft) => void;
  reorderOption: (groupKey: string, fromKey: string, toKey: string) => void;
  removeOption: (groupKey: string, optionKey: string) => void;
}) {
  const { t } = useI18n();
  const change = (next: (draft: OptionDraft) => OptionDraft) => changeOption(groupKey, option.key, next);
  return (
    <div
      className={styles.optionRow}
      onDragOver={(event) => event.preventDefault()}
      onDrop={(event) => {
        event.preventDefault();
        const from = event.dataTransfer.getData('text/plain');
        if (from) reorderOption(groupKey, from, option.key);
      }}
    >
      <div className={styles.fieldRow}>
        <TextField
          label={t('opt.optionNameAr')}
          dir="rtl"
          value={option.nameAr}
          disabled={locked}
          error={nameProblem}
          onChange={(event) => change((draft) => ({ ...draft, nameAr: event.target.value }))}
        />
        <TextField
          label={t('opt.optionNameEn')}
          dir="ltr"
          value={option.nameEn}
          disabled={locked}
          onChange={(event) => change((draft) => ({ ...draft, nameEn: event.target.value }))}
        />
        <TextField
          label={t('opt.price', { unit: t('common.egp') })}
          inputMode="decimal"
          dir="ltr"
          value={option.price}
          disabled={locked}
          error={priceProblem}
          onChange={(event) => change((draft) => ({ ...draft, price: event.target.value }))}
        />
      </div>
      <div className={styles.optionTools}>
        <span
          className={styles.handle}
          role="button"
          tabIndex={0}
          aria-label={t('opt.reorder')}
          draggable={!locked}
          aria-disabled={locked}
          onDragStart={(event) => {
            event.dataTransfer.setData('text/plain', option.key);
            event.dataTransfer.effectAllowed = 'move';
          }}
        >
          ⋮⋮
        </span>
        <Toggle
          checked={option.available}
          label={t(option.available ? 'opt.availableOn' : 'opt.availableOff')}
          disabled={locked}
          onChange={() => change((draft) => ({ ...draft, available: !draft.available }))}
        />
        <Button variant="ghost" onClick={() => removeOption(groupKey, option.key)} disabled={locked}>
          {t('opt.removeOption')}
        </Button>
      </div>
    </div>
  );
});
