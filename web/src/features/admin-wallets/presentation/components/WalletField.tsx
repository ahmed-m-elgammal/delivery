'use client';

// One row of a Wallets card: what the number is, the bounds the server enforces,
// and the field that edits it. A key whose rule row is missing shows its value
// and says why it cannot be edited here, instead of offering a field that
// update_settings would refuse every time.
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { formatAmountFromPiasters, formatMoney } from '@/lib/format';
import type { SettingValue } from '@/features/settings/domain/setting-definitions';
import type { DraftError, SettingDraft } from '@/features/settings/domain/setting-values';
import { boundsFor, definitionOf, type WalletKey, type WalletRule } from '../../domain/wallets';
import styles from './wallets.module.css';

/**
 * Bounds arrive as typed text: pounds for money, the number itself otherwise.
 * Whole pounds are grouped through the money formatter, so a limit reads
 * 1,000,000 rather than 1000000.
 */
function shown(text: string, locale: Parameters<typeof formatMoney>[1]): string {
  return /^\d+$/.test(text) ? formatAmountFromPiasters(Number(text) * 100, locale) : text;
}

export function WalletField({
  item,
  rule,
  value,
  draft,
  error,
  disabled,
  onChange,
}: {
  item: WalletKey;
  rule: WalletRule | undefined;
  value: SettingValue | undefined;
  draft: SettingDraft;
  error: DraftError | null;
  disabled: boolean;
  onChange: (draft: SettingDraft) => void;
}) {
  const { t, locale } = useI18n();
  const label = t(`admin.wallets.f.${item.key}.label`);
  const definition = definitionOf(item, rule);
  const bounds = boundsFor(item, rule);
  const boundsLine =
    bounds === null
      ? null
      : t('admin.wallets.bounds', {
          min: shown(bounds.min, locale),
          max: shown(bounds.max, locale),
        });
  const message =
    error === null
      ? null
      : error === 'range'
        ? t('admin.wallets.error.range', {
            min: bounds === null ? '' : shown(bounds.min, locale),
            max: bounds === null ? '' : shown(bounds.max, locale),
          })
        : t(`admin.wallets.error.${error}`);

  const plain =
    value === null || value === undefined || value === ''
      ? t('admin.wallets.notSet')
      : typeof value === 'boolean'
        ? value
          ? t('admin.wallets.on')
          : t('admin.wallets.off')
        : typeof value === 'number'
          ? formatMoney(value, locale, t('common.egp'))
          : String(value);

  return (
    <li className={styles.row}>
      <div className={styles.rowText}>
        <span className={styles.rowLabel}>{label}</span>
        <span className={styles.rowHint}>{t(`admin.wallets.f.${item.key}.hint`)}</span>
        {definition === null ? (
          <span className={styles.rowWarn}>{t('admin.wallets.ruleMissing')}</span>
        ) : boundsLine === null ? null : (
          <span className={styles.rowBounds}>{boundsLine}</span>
        )}
      </div>
      {definition === null ? (
        <span className={styles.rowValue}>{plain}</span>
      ) : definition.kind === 'bool' ? (
        <Toggle
          checked={draft === true}
          label={draft === true ? t('admin.wallets.on') : t('admin.wallets.off')}
          ariaLabel={label}
          disabled={disabled}
          onChange={() => onChange(draft !== true)}
        />
      ) : (
        <div className={styles.field}>
          <TextField
            label={label}
            hideLabel
            value={String(draft)}
            inputMode={
              definition.kind === 'phone' ? 'tel' : definition.kind === 'template' ? 'text' : 'decimal'
            }
            // a USSD string is read left to right even on an Arabic screen: the
            // stars at either end would swap places and it would read backwards
            dir={definition.kind === 'template' ? 'ltr' : undefined}
            placeholder={definition.nullable ? t('admin.wallets.notSet') : undefined}
            error={message}
            disabled={disabled}
            trailing={
              definition.kind === 'piasters' ? (
                <span className={styles.unit}>{t('common.egp')}</span>
              ) : undefined
            }
            onChange={(event) => onChange(event.target.value)}
          />
        </div>
      )}
    </li>
  );
}
