'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { SettingDefinition } from '../../domain/setting-definitions';
import type { DraftError, SettingDraft } from '../../domain/setting-values';
import { boundsText } from '../../domain/setting-values';
import { choiceLabel } from './setting-labels';
import styles from './settings.module.css';

interface SettingControlProps {
  def: SettingDefinition;
  draft: SettingDraft;
  error: DraftError | null;
  disabled: boolean;
  onChange: (draft: SettingDraft) => void;
}

/** The input for one setting: a switch, a set of choices, or a field. */
export function SettingControl({ def, draft, error, disabled, onChange }: SettingControlProps) {
  const { t, locale } = useI18n();
  const label = t(`admin.settings.s.${def.key}.label`);

  if (def.kind === 'bool') {
    return (
      <Toggle
        checked={draft === true}
        label={draft === true ? t('admin.settings.on') : t('admin.settings.off')}
        ariaLabel={label}
        disabled={disabled}
        onChange={() => onChange(draft !== true)}
      />
    );
  }

  if (def.kind === 'choice') {
    return (
      <div className={styles.choices} role="group" aria-label={label}>
        {def.options?.map((option) => (
          <Button
            key={option}
            // the chosen option is a soft brand surface, so the crimson fill on
            // this screen keeps one meaning: the save
            variant={String(option) === draft ? 'tonal' : 'secondary'}
            aria-pressed={String(option) === draft}
            disabled={disabled}
            onClick={() => onChange(String(option))}
          >
            {choiceLabel(def, option, t, locale)}
          </Button>
        ))}
      </div>
    );
  }

  const unit =
    def.kind === 'piasters' ? t('common.egp') : def.unit === 'none' ? null : t(`admin.settings.unit.${def.unit}`);
  const { min, max } = boundsText(def);
  const message =
    error === null
      ? null
      : error === 'range'
        ? t('admin.settings.error.range', { min: formatCount(Number(min), locale), max: formatCount(Number(max), locale) })
        : t(`admin.settings.error.${error}`);

  return (
    <div className={styles.field}>
      <TextField
        label={label}
        hideLabel
        value={String(draft)}
        inputMode={def.kind === 'phone' || def.kind === 'int' ? 'numeric' : 'decimal'}
        placeholder={def.nullable ? t('admin.settings.notSet') : undefined}
        error={message}
        disabled={disabled}
        trailing={unit ? <span className={styles.unit}>{unit}</span> : undefined}
        onChange={(event) => onChange(event.target.value)}
      />
    </div>
  );
}
