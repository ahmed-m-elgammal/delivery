'use client';

// A vendor's new code. It saves as a draft: the switch on the row is what sends
// it to Marketak for approval, so a vendor never puts a code live from a form.
import { Button } from '@/components/ui/Button';
import { DateField } from '@/components/ui/DateField';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { PromoKind } from '../../domain/promos';
import type { PromosState } from '../usePromos';
import styles from './promos.module.css';

// products-only: a vendor code that touches delivery is refused by the server
// (0142, 0143), so the form does not offer one
const KINDS: PromoKind[] = ['percent', 'fixed'];

const FIELD_ERRORS: Record<string, string[]> = {
  code: ['promo_code_required', 'promo_code_invalid', 'promo_code_taken'],
  value: ['promo_value_invalid'],
  dates: ['promo_dates_invalid', 'promo_expired'],
};

export function NewPromoForm({ state }: { state: PromosState }) {
  const { t } = useI18n();
  const draft = state.draft;
  if (!draft) return null;
  const failure = state.failure;
  const message = failure ? t(`promo.error.${failure}`) : null;
  const fieldError = (field: string) =>
    failure && FIELD_ERRORS[field]?.includes(failure) ? message : null;
  const shown = Object.values(FIELD_ERRORS).some((codes) => failure && codes.includes(failure));

  return (
    <section className={styles.form} aria-labelledby="new-promo-title">
      <h2 className={styles.formTitle} id="new-promo-title">
        {t('promo.form.title')}
      </h2>
      <TextField
        label={t('promo.form.code')}
        value={draft.code}
        maxLength={32}
        dir="ltr"
        error={fieldError('code')}
        onChange={(event) => state.change({ code: event.target.value })}
      />
      {fieldError('code') ? null : <p className={styles.detail}>{t('promo.form.codeHint')}</p>}
      <div className={styles.pair}>
        <div className={styles.area}>
          <label className={styles.areaLabel} htmlFor="promo-kind">
            {t('promo.form.kind')}
          </label>
          <select
            id="promo-kind"
            className={styles.select}
            value={draft.kind}
            onChange={(event) => state.change({ kind: event.target.value as PromoKind })}
          >
            {KINDS.map((kind) => (
              <option key={kind} value={kind}>
                {t(`promo.kind.${kind}`)}
              </option>
            ))}
          </select>
        </div>
        <TextField
          label={
            draft.kind === 'percent' ? t('promo.form.valuePercent') : t('promo.form.valueFixed')
          }
          value={draft.value}
          inputMode="decimal"
          dir="ltr"
          error={fieldError('value')}
          onChange={(event) => state.change({ value: event.target.value })}
        />
      </div>
      <div className={styles.pair}>
        <DateField
          label={t('promo.form.start')}
          value={draft.startDay}
          onChange={(day) => state.change({ startDay: day })}
        />
        <DateField
          label={t('promo.form.end')}
          value={draft.endDay}
          onChange={(day) => state.change({ endDay: day })}
        />
      </div>
      {fieldError('dates') ? (
        <span className={styles.failure} role="alert">
          {fieldError('dates')}
        </span>
      ) : null}
      <p className={styles.detail}>{t('promo.form.hint')}</p>
      {failure && !shown ? (
        <span className={styles.failure} role="alert">
          {message}
        </span>
      ) : null}
      <div className={styles.actions}>
        <Button variant="secondary" onClick={state.cancel} disabled={state.busy}>
          {t('promo.form.cancel')}
        </Button>
        <Button onClick={() => void state.save()} disabled={state.busy}>
          {state.busy ? t('promo.form.saving') : t('promo.form.save')}
        </Button>
      </div>
    </section>
  );
}
