'use client';

import type { ReactNode } from 'react';
import { Button } from '@/components/ui/Button';
import { DateField } from '@/components/ui/DateField';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import {
  APPLIES_TO,
  DISCOUNT_TYPES,
  REUSE_MODES,
  type PromoFailure,
} from '../../domain/promos';
import type { AdminPromosState } from '../useAdminPromos';
import styles from './promos.module.css';

const FIELD_ERRORS: Record<string, PromoFailure[]> = {
  code: ['promo_code_required', 'promo_code_invalid', 'promo_code_taken'],
  value: ['promo_value_invalid'],
  cap: ['promo_max_discount_invalid'],
  limit: ['promo_limit_invalid'],
  dates: ['promo_dates_invalid', 'promo_expired'],
};

function Pick({ id, label, children }: { id: string; label: string; children: ReactNode }) {
  return (
    <div className={styles.area}>
      <label className={styles.areaLabel} htmlFor={id}>
        {label}
      </label>
      {children}
    </div>
  );
}

/** Create or edit one platform promo. Cash only, so there is no payment field. */
export function PromoForm({ state }: { state: AdminPromosState }) {
  const { t } = useI18n();
  const draft = state.draft;
  if (!draft) return null;
  const failure = state.failure;
  const message = failure ? t(`adminPromos.error.${failure}`) : null;
  const fieldError = (field: string) =>
    failure && FIELD_ERRORS[field]?.includes(failure) ? message : null;
  const shown = Object.values(FIELD_ERRORS).some((codes) => failure && codes.includes(failure));
  const free = draft.discountType === 'free_delivery';

  return (
    <section className={styles.form} aria-labelledby="promo-form-title">
      <h2 className={styles.formTitle} id="promo-form-title">
        {draft.id ? t('adminPromos.form.editTitle') : t('adminPromos.form.newTitle')}
      </h2>
      <TextField
        label={t('adminPromos.form.code')}
        value={draft.code}
        maxLength={32}
        dir="ltr"
        error={fieldError('code')}
        onChange={(event) => state.change({ code: event.target.value })}
      />
      {/* the field's own error already states the rule, so the hint steps aside */}
      {fieldError('code') ? null : <p className={styles.hint}>{t('adminPromos.form.codeHint')}</p>}
      <div className={styles.pair}>
        <Pick id="promo-type" label={t('adminPromos.form.type')}>
          <select
            id="promo-type"
            className={styles.select}
            value={draft.discountType}
            onChange={(event) =>
              state.change({ discountType: event.target.value as typeof draft.discountType })
            }
          >
            {DISCOUNT_TYPES.map((type) => (
              <option key={type} value={type}>
                {t(`adminPromos.type.${type}`)}
              </option>
            ))}
          </select>
        </Pick>
        {free ? null : (
          <Pick id="promo-applies" label={t('adminPromos.form.appliesTo')}>
            <select
              id="promo-applies"
              className={styles.select}
              value={draft.appliesTo}
              onChange={(event) =>
                state.change({ appliesTo: event.target.value as typeof draft.appliesTo })
              }
            >
              {APPLIES_TO.map((target) => (
                <option key={target} value={target}>
                  {t(`adminPromos.applies.${target}`)}
                </option>
              ))}
            </select>
          </Pick>
        )}
      </div>
      {free ? null : (
        <div className={styles.pair}>
          <TextField
            label={
              draft.discountType === 'percent'
                ? t('adminPromos.form.valuePercent')
                : t('adminPromos.form.valueFixed')
            }
            value={draft.value}
            inputMode="decimal"
            dir="ltr"
            error={fieldError('value')}
            onChange={(event) => state.change({ value: event.target.value })}
          />
          {draft.discountType === 'percent' ? (
            <TextField
              label={t('adminPromos.form.cap')}
              value={draft.maxDiscount}
              inputMode="decimal"
              dir="ltr"
              error={fieldError('cap')}
              onChange={(event) => state.change({ maxDiscount: event.target.value })}
            />
          ) : null}
        </div>
      )}
      <div className={styles.pair}>
        <TextField
          label={t('adminPromos.form.limit')}
          value={draft.totalLimit}
          inputMode="numeric"
          dir="ltr"
          error={fieldError('limit')}
          onChange={(event) => state.change({ totalLimit: event.target.value })}
        />
        <Pick id="promo-reuse" label={t('adminPromos.form.reuse')}>
          <select
            id="promo-reuse"
            className={styles.select}
            value={draft.reuseMode}
            onChange={(event) =>
              state.change({ reuseMode: event.target.value as typeof draft.reuseMode })
            }
          >
            {REUSE_MODES.map((mode) => (
              <option key={mode} value={mode}>
                {t(`adminPromos.reuse.${mode}`)}
              </option>
            ))}
          </select>
        </Pick>
      </div>
      <div className={styles.pair}>
        <DateField
          label={t('adminPromos.form.start')}
          value={draft.startDay}
          onChange={(day) => state.change({ startDay: day })}
        />
        <DateField
          label={t('adminPromos.form.end')}
          value={draft.endDay}
          onChange={(day) => state.change({ endDay: day })}
        />
      </div>
      {fieldError('dates') ? (
        <span className={styles.error} role="alert">
          {fieldError('dates')}
        </span>
      ) : null}
      <p className={styles.hint}>{t('adminPromos.form.offHint')}</p>
      {failure && !shown ? (
        <span className={styles.error} role="alert">
          {message}
        </span>
      ) : null}
      <div className={styles.actions}>
        <Button variant="secondary" onClick={state.cancel} disabled={state.busy}>
          {t('adminPromos.form.cancel')}
        </Button>
        <Button onClick={() => void state.save()} disabled={state.busy}>
          {state.busy ? t('adminPromos.form.saving') : t('adminPromos.form.save')}
        </Button>
      </div>
    </section>
  );
}
