'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import type { OptionDraft } from '../../domain/optionDrafts';
import type { ItemOptionsState } from '../useItemOptions';
import { fieldProblem } from '../optionProblemKeys';
import styles from './options.module.css';

/**
 * One option in a group: its two names, the add-on it costs, and the switch
 * that takes it off the menu without deleting it. The arrows move it, because
 * the order of the array is the sort_order a customer sees (0168 numbers the
 * rows in the order they arrive).
 */
export function OptionRow({
  groupKey,
  option,
  index,
  count,
  state,
}: {
  groupKey: string;
  option: OptionDraft;
  index: number;
  count: number;
  state: ItemOptionsState;
}) {
  const { t } = useI18n();
  const problems = state.problems;
  const change = (next: (draft: OptionDraft) => OptionDraft) =>
    state.changeOption(groupKey, option.key, next);
  return (
    <div className={styles.optionRow}>
      <div className={styles.fieldRow}>
        <TextField
          label={t('opt.optionNameAr')}
          dir="rtl"
          value={option.nameAr}
          error={fieldProblem(t, problems, groupKey, ['optionNameMissing', 'duplicateName'], option.key)}
          onChange={(event) => change((draft) => ({ ...draft, nameAr: event.target.value }))}
        />
        <TextField
          label={t('opt.optionNameEn')}
          dir="ltr"
          value={option.nameEn}
          onChange={(event) => change((draft) => ({ ...draft, nameEn: event.target.value }))}
        />
        <TextField
          label={t('opt.price', { unit: t('common.egp') })}
          inputMode="decimal"
          dir="ltr"
          value={option.price}
          error={fieldProblem(t, problems, groupKey, ['priceBad', 'priceNegative'], option.key)}
          onChange={(event) => change((draft) => ({ ...draft, price: event.target.value }))}
        />
      </div>
      <div className={styles.optionTools}>
        <Toggle
          checked={option.available}
          label={t(option.available ? 'opt.availableOn' : 'opt.availableOff')}
          onChange={() => change((draft) => ({ ...draft, available: !draft.available }))}
        />
        <Button variant="ghost" onClick={() => state.moveOption(groupKey, option.key, -1)} disabled={index === 0}>
          {t('opt.moveUp')}
        </Button>
        <Button
          variant="ghost"
          onClick={() => state.moveOption(groupKey, option.key, 1)}
          disabled={index === count - 1}
        >
          {t('opt.moveDown')}
        </Button>
        <Button variant="ghost" onClick={() => state.removeOption(groupKey, option.key)}>
          {t('opt.removeOption')}
        </Button>
      </div>
    </div>
  );
}
