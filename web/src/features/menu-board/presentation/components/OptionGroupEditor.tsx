'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { OptionGroupDraft, OptionProblemCode } from '../../domain/optionDrafts';
import type { ItemOptionsState } from '../useItemOptions';
import { fieldProblem, optionProblemText } from '../optionProblemKeys';
import { OptionRow } from './OptionRow';
import styles from './options.module.css';

/**
 * One group: its name in both languages, whether it is one answer or any
 * number, the bounds the vendor sets, and the options inside it.
 *
 * A 'choice' group is one answer by definition, so its maximum is not asked
 * for: the server reads it as 1 (0164), and a minimum above one is refused
 * before the proposal is queued because no customer could ever satisfy it.
 */
export function OptionGroupEditor({
  group,
  state,
  locked,
}: {
  group: OptionGroupDraft;
  state: ItemOptionsState;
  /** A change is already waiting for this item, so nothing here can be sent. */
  locked: boolean;
}) {
  const { t } = useI18n();
  const problems = state.problems;
  const change = (next: (draft: OptionGroupDraft) => OptionGroupDraft) =>
    state.changeGroup(group.key, next);
  const noOptions = problems.some((problem) => problem.groupKey === group.key && problem.code === 'noOptions');
  // each bound error lands on the field it is about: what the vendor typed as
  // the least stays on the least, and everything about the most lands on the most
  const minCodes: OptionProblemCode[] =
    group.kind === 'choice'
      ? ['minBad', 'minAboveOne', 'boundsAboveCount', 'minAboveAvailable']
      : ['minBad', 'minAboveAvailable'];
  const maxCodes: OptionProblemCode[] = ['maxBad', 'minAboveMax', 'boundsAboveCount'];
  const optionCodes: OptionProblemCode[] = ['optionNameMissing', 'duplicateName'];
  return (
    <div
      className={styles.groupCard}
      onDragOver={(event) => event.preventDefault()}
      onDrop={(event) => {
        const from = event.dataTransfer.getData('application/x-option-group');
        if (!from) return;
        event.preventDefault();
        event.stopPropagation();
        state.reorderGroup(from, group.key);
      }}
    >
      <div className={styles.groupTools}>
        <span
          className={styles.handle}
          role="button"
          tabIndex={0}
          aria-label={t('opt.reorder')}
          draggable={!locked}
          aria-disabled={locked}
          onDragStart={(event) => {
            event.dataTransfer.setData('application/x-option-group', group.key);
            event.dataTransfer.effectAllowed = 'move';
          }}
        >
          ⋮⋮
        </span>
        <Button variant="ghost" onClick={() => state.removeGroup(group.key)} disabled={locked}>
          {t('opt.removeGroup')}
        </Button>
      </div>
      <div className={styles.fieldRow}>
        <TextField
          label={t('opt.groupNameAr')}
          dir="rtl"
          value={group.nameAr}
          disabled={locked}
          error={fieldProblem(t, problems, group.key, ['groupNameMissing'])}
          onChange={(event) => change((draft) => ({ ...draft, nameAr: event.target.value }))}
        />
        <TextField
          label={t('opt.groupNameEn')}
          dir="ltr"
          value={group.nameEn}
          disabled={locked}
          onChange={(event) => change((draft) => ({ ...draft, nameEn: event.target.value }))}
        />
      </div>
      <div className={styles.groupTools} role="group" aria-label={t('opt.kind')}>
        <Button
          variant={group.kind === 'choice' ? 'tonal' : 'secondary'}
          aria-pressed={group.kind === 'choice'}
          disabled={locked}
          onClick={() =>
            change((draft) => ({
              ...draft,
              kind: 'choice',
              // a one-answer group cannot ask for two, so the minimum follows the kind
              minSelect: Number(draft.minSelect) > 1 ? '1' : draft.minSelect,
            }))
          }
        >
          {t('opt.kindChoice')}
        </Button>
        <Button
          variant={group.kind === 'extra' ? 'tonal' : 'secondary'}
          aria-pressed={group.kind === 'extra'}
          disabled={locked}
          onClick={() => change((draft) => ({ ...draft, kind: 'extra' }))}
        >
          {t('opt.kindExtra')}
        </Button>
      </div>
      <div className={styles.fieldRow}>
        <TextField
          label={t('opt.min')}
          inputMode="numeric"
          dir="ltr"
          value={group.minSelect}
          disabled={locked}
          error={fieldProblem(t, problems, group.key, minCodes)}
          onChange={(event) => change((draft) => ({ ...draft, minSelect: event.target.value }))}
        />
        {group.kind === 'extra' ? (
          <TextField
            label={t('opt.max')}
            placeholder={t('opt.maxHint')}
            inputMode="numeric"
            dir="ltr"
            value={group.maxSelect}
            disabled={locked}
            error={fieldProblem(t, problems, group.key, maxCodes)}
            onChange={(event) => change((draft) => ({ ...draft, maxSelect: event.target.value }))}
          />
        ) : null}
      </div>
      {noOptions ? (
        <p className={styles.problem} role="alert">
          {optionProblemText(t, 'noOptions')}
        </p>
      ) : null}
      {group.options.map((option) => (
        <OptionRow
          key={option.key}
          groupKey={group.key}
          option={option}
          nameProblem={fieldProblem(t, problems, group.key, optionCodes, option.key)}
          priceProblem={fieldProblem(t, problems, group.key, ['priceBad', 'priceNegative'], option.key)}
          locked={locked}
          changeOption={state.changeOption}
          reorderOption={state.reorderOption}
          removeOption={state.removeOption}
        />
      ))}
      <div className={styles.actions}>
        <Button variant="secondary" onClick={() => state.addOption(group.key)} disabled={locked}>
          {t('opt.addOption')}
        </Button>
      </div>
    </div>
  );
}
