'use client';

// The fields of one offer, inside the side sheet. Title and text are written in
// both languages, and the sheet's own footer saves, so the form never carries a
// second filled button.
import { Callout } from '@/components/ui/Callout';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { BODY_MAX, TITLE_MAX } from '../../domain/offers';
import type { AdminOffersState } from '../useAdminOffers';
import styles from './offers.module.css';

export function OfferForm({ state }: { state: AdminOffersState }) {
  const { t } = useI18n();
  const draft = state.draft;
  if (!draft) return null;
  const failure = state.failure;
  const error = (...codes: string[]) =>
    failure && codes.includes(failure) ? t(`offers.error.${failure}`) : null;

  return (
    <div className={styles.formStack}>
      <div className={styles.pair}>
        <TextField
          label={t('offers.form.titleAr')}
          value={draft.titleAr}
          maxLength={TITLE_MAX}
          dir="rtl"
          error={error('title_missing', 'title_long')}
          onChange={(event) => state.change({ titleAr: event.target.value })}
        />
        <TextField
          label={t('offers.form.titleEn')}
          value={draft.titleEn}
          maxLength={TITLE_MAX}
          dir="ltr"
          onChange={(event) => state.change({ titleEn: event.target.value })}
        />
      </div>
      <div className={styles.pair}>
        <div className={styles.area}>
          <label className={styles.areaLabel} htmlFor="offer-body-ar">
            {t('offers.form.bodyAr')}
          </label>
          <textarea
            id="offer-body-ar"
            className={styles.textarea}
            value={draft.bodyAr}
            maxLength={BODY_MAX}
            dir="rtl"
            rows={4}
            onChange={(event) => state.change({ bodyAr: event.target.value })}
          />
        </div>
        <div className={styles.area}>
          <label className={styles.areaLabel} htmlFor="offer-body-en">
            {t('offers.form.bodyEn')}
          </label>
          <textarea
            id="offer-body-en"
            className={styles.textarea}
            value={draft.bodyEn}
            maxLength={BODY_MAX}
            dir="ltr"
            rows={4}
            onChange={(event) => state.change({ bodyEn: event.target.value })}
          />
        </div>
      </div>
      {error('body_missing', 'body_long') ? (
        <span className={styles.error} role="alert">
          {error('body_missing', 'body_long')}
        </span>
      ) : null}
      <div>
        <TextField
          label={t('offers.form.code')}
          value={draft.promoCode}
          maxLength={32}
          dir="ltr"
          error={error('code_invalid')}
          onChange={(event) => state.change({ promoCode: event.target.value })}
        />
        <p className={styles.hint}>{t('offers.form.codeHint')}</p>
      </div>
      <div className={styles.pair}>
        <TextField
          label={t('offers.form.start')}
          type="date"
          value={draft.startDay}
          onChange={(event) => state.change({ startDay: event.target.value })}
        />
        <TextField
          label={t('offers.form.end')}
          type="date"
          value={draft.endDay}
          min={draft.startDay}
          error={error('dates_invalid')}
          onChange={(event) => state.change({ endDay: event.target.value })}
        />
      </div>
      <Toggle
        checked={draft.isActive}
        label={t('offers.form.active')}
        hint={t('offers.form.activeHint')}
        onChange={() => state.change({ isActive: !draft.isActive })}
      />
      {error('not_allowed', 'failed') ? (
        <Callout tone="danger">{error('not_allowed', 'failed')}</Callout>
      ) : null}
    </div>
  );
}
