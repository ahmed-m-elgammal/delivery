'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { OptionGroupDraft } from '../../domain/optionDrafts';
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
  index,
  count,
  state,
}: {
  group: OptionGroupDraft;
  index: number;
  count: number;
  state: ItemOptionsState;
}) {
  const { t } = useI18n();
  const problems = state.problems;
  const change = (next: (draft: OptionGroupDraft) => OptionGroupDraft) =>
    state.changeGroup(group.key, next);
  const noOptions = problems.some((problem) => problem.groupKey === group.key && problem.code === 'noOptions');
  return (
    <div className={styles.groupCard}>
      <div className={styles.groupTools}>
        <Button variant="ghost" onClick={() => state.moveGroup(group.key, -1)} disabled={index === 0}>
          {t('opt.moveUp')}
        </Button>
        <Button variant="ghost" onClick={() => state.moveGroup(group.key, 1)} disabled={index === count - 1}>
          {t('opt.moveDown')}
        </Button>
        <Button variant="ghost" onClick={() => state.removeGroup(group.key)}>
          {t('opt.removeGroup')}
        </Button>
      </div>
      <div className={styles.fieldRow}>
        <TextField
          label={t('opt.groupNameAr')}
          dir="rtl"
          value={group.nameAr}
          error={fieldProblem(t, problems, group.key, ['groupNameMissing'])}
          onChange={(event) => change((draft) => ({ ...draft, nameAr: event.target.value }))}
        />
        <TextField
          label={t('opt.groupNameEn')}
          dir="ltr"
          value={group.nameEn}
          onChange={(event) => change((draft) => ({ ...draft, nameEn: event.target.value }))}
        />
      </div>
      <div className={styles.groupTools} role="group" aria-label={t('opt.kind')}>
        <Button
          variant={group.kind === 'choice' ? 'tonal' : 'secondary'}
          aria-pressed={group.kind === 'choice'}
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
          error={
            fieldProblem(t, problems, group.key, ['minBad', 'minAboveOne', 'minAboveMax', 'boundsAboveCount']) ??
            undefined
          }
          onChange={(event) => change((draft) => ({ ...draft, minSelect: event.target.value }))}
        />
        {group.kind === 'extra' ? (
          <TextField
            label={t('opt.max')}
            placeholder={t('opt.maxHint')}
            inputMode="numeric"
            dir="ltr"
            value={group.maxSelect}
            error={fieldProblem(t, problems, group.key, ['maxBad'])}
            onChange={(event) => change((draft) => ({ ...draft, maxSelect: event.target.value }))}
          />
        ) : null}
      </div>
      {noOptions ? (
        <p className={styles.problem} role="alert">
          {optionProblemText(t, 'noOptions')}
        </p>
      ) : null}
      {group.options.map((option, optionIndex) => (
        <OptionRow
          key={option.key}
          groupKey={group.key}
          option={option}
          index={optionIndex}
          count={group.options.length}
          state={state}
        />
      ))}
      <div className={styles.actions}>
        <Button variant="secondary" onClick={() => state.addOption(group.key)}>
          {t('opt.addOption')}
        </Button>
      </div>
    </div>
  );
}
