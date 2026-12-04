'use client';

import type { FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { piastersToPoundsInput } from '../../../admin-money/domain/amount';
import type { SettlementsState } from '../useSettlements';
import styles from './settlements.module.css';

/** The one place an admin records cash. Amount in pounds; the server checks it against the balance. */
export function SettleForm({ state }: { state: SettlementsState }) {
  const { t } = useI18n();
  const account = state.selected;
  if (!account) return null;
  const submit = (event: FormEvent) => {
    event.preventDefault();
    void state.settle();
  };
  return (
    <form className={styles.form} onSubmit={submit}>
      <p className={styles.formHint}>{t(`admin.settlements.${state.type}.hint`)}</p>
      <TextField
        label={t(`admin.settlements.${state.type}.amount`)}
        inputMode="decimal"
        dir="ltr"
        value={state.amount}
        error={state.amountError ? t(`admin.settlements.amount.${state.amountError}`) : null}
        onChange={(event) => state.setAmount(event.target.value)}
      />
      <TextField
        label={t('admin.settlements.note')}
        value={state.note}
        maxLength={200}
        onChange={(event) => state.setNote(event.target.value)}
      />
      <div className={styles.formActions}>
        <Button
          type="button"
          variant="secondary"
          disabled={state.saving || account.balancePiasters <= 0}
          onClick={() => state.setAmount(piastersToPoundsInput(account.balancePiasters))}
        >
          {t('admin.settlements.all')}
        </Button>
        <Button
          type="submit"
          disabled={state.saving || state.amount.trim() === '' || state.amountError !== null}
        >
          {state.saving ? t('common.working') : t(`admin.settlements.${state.type}.submit`)}
        </Button>
      </div>
      {state.justSettled !== null ? (
        <p className={styles.done} role="status">
          {t('admin.settlements.done')} <PriceLabel piasters={state.justSettled} />
        </p>
      ) : null}
      {state.error ? (
        <p className={styles.error} role="alert">
          {t(`admin.settlements.error.${state.error}`)}
        </p>
      ) : null}
    </form>
  );
}
