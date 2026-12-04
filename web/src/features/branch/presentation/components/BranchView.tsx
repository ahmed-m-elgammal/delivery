'use client';

import { Button } from '@/components/ui/Button';
import { LinkButton } from '@/components/ui/LinkButton';
import { Pill } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { formatDate, formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import {
  PREP_TIME_MAX,
  PREP_TIME_MIN,
  PREP_TIME_STEP,
  dialablePhone,
  type BranchClosure,
} from '../../domain/branch';
import type { BranchState } from '../useBranch';
import styles from './branch.module.css';

export function BranchView({ state }: { state: BranchState }) {
  const { t, locale } = useI18n();
  const ar = locale === 'ar';
  const { draft } = state;

  if (state.loading) {
    return (
      <div className={styles.page}>
        <p className={styles.hint} role="status">{t('branch.loading')}</p>
      </div>
    );
  }

  if (!draft) {
    return (
      <div className={styles.page}>
        <p className={styles.error} role="alert">
          {t(`branch.error.${state.error ?? 'failed'}`)}
        </p>
        <div className={styles.footer}>
          <Button variant="secondary" onClick={() => void state.reload()}>
            {t('branch.retry')}
          </Button>
        </div>
      </div>
    );
  }

  const name = ar ? draft.nameAr : draft.nameEn;
  const address = ar ? draft.addressAr : draft.addressEn;
  const language = ar ? t('branch.inArabic') : t('branch.inEnglish');

  const prepTime = (minutes: number) =>
    formatPlural(minutes, locale, t, {
      one: 'branch.minutes.one',
      two: 'branch.minutes.two',
      few: 'branch.minutes.few',
      many: 'branch.minutes.many',
    });

  const closureRange = (closure: BranchClosure) => {
    const from = formatDate(closure.startsAt, locale);
    if (closure.startsAt === closure.endsAt) return from;
    return t('branch.closureRange', { from, to: formatDate(closure.endsAt, locale) });
  };

  const footerNote = () => {
    if (state.error) return null;
    if (state.saved) return t('branch.saved');
    return state.dirty ? t('branch.unsaved') : null;
  };

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('branch.subtitle')}</p>
      </header>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('branch.detailsTitle')}</h2>
        <TextField
          label={`${t('branch.name')} · ${language}`}
          value={name}
          maxLength={120}
          onChange={(event) => state.setName(event.target.value, locale)}
        />
        <TextField
          label={`${t('branch.address')} · ${language}`}
          value={address}
          maxLength={300}
          onChange={(event) => state.setAddress(event.target.value, locale)}
        />
        <p className={styles.hint}>{t('branch.otherLanguageHint')}</p>
        <div className={styles.row}>
          <div className={styles.rowText}>
            <span className={styles.rowLabel}>{t('branch.prepTime')}</span>
            <span className={styles.hint}>{t('branch.prepTimeHint')}</span>
          </div>
          <div className={styles.stepper}>
            <button
              type="button"
              className={styles.stepButton}
              aria-label={t('branch.prepLess')}
              onClick={() => state.setPrepTime(draft.prepTimeMin - PREP_TIME_STEP)}
              disabled={draft.prepTimeMin <= PREP_TIME_MIN}
            >
              −
            </button>
            <span className={styles.stepValue}>{prepTime(draft.prepTimeMin)}</span>
            <button
              type="button"
              className={styles.stepButton}
              aria-label={t('branch.prepMore')}
              onClick={() => state.setPrepTime(draft.prepTimeMin + PREP_TIME_STEP)}
              disabled={draft.prepTimeMin >= PREP_TIME_MAX}
            >
              +
            </button>
          </div>
        </div>
        <div className={styles.row}>
          <div className={styles.rowText}>
            <span className={styles.rowLabel}>{t('branch.onPlatform')}</span>
            <span className={styles.hint}>{t('branch.onPlatformHint')}</span>
          </div>
          <Pill tone={draft.isActive ? 'success' : 'neutral'}>
            {draft.isActive ? t('branch.visible') : t('branch.hidden')}
          </Pill>
        </div>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('branch.phonesTitle')}</h2>
        <p className={styles.hint}>{t('branch.phonesHint')}</p>
        {draft.phones.length === 0 ? (
          <p className={styles.hint}>{t('branch.phonesEmpty')}</p>
        ) : (
          <ul className={styles.phones}>
            {draft.phones.map((phone) => (
              <li key={phone} className={styles.phone}>
                <span className={styles.phoneNumber}>
                  <span dir="ltr">{phone}</span>
                </span>
                <span className={styles.phoneActions}>
                  <a className={styles.phoneAction} href={`tel:${dialablePhone(phone)}`}>
                    {t('branch.call')}
                  </a>
                  <a
                    className={styles.phoneAction}
                    href={`https://wa.me/${dialablePhone(phone)}`}
                    target="_blank"
                    rel="noreferrer"
                  >
                    {t('branch.whatsapp')}
                  </a>
                  <button
                    type="button"
                    className={styles.phoneAction}
                    onClick={() => state.removePhone(phone)}
                  >
                    {t('branch.removePhone')}
                  </button>
                </span>
              </li>
            ))}
          </ul>
        )}
        <div className={styles.addPhone}>
          <TextField
            label={t('branch.newPhone')}
            value={state.phoneInput}
            inputMode="tel"
            dir="ltr"
            placeholder="+201000000000"
            error={state.phoneInput !== '' && state.phoneBlocked ? t('branch.phoneInvalid') : null}
            onChange={(event) => state.setPhoneInput(event.target.value)}
            onKeyDown={(event) => {
              if (event.key === 'Enter') state.addPhone();
            }}
          />
          <Button
            variant="secondary"
            onClick={state.addPhone}
            disabled={state.phoneInput === '' || state.phoneBlocked}
          >
            {t('branch.addPhone')}
          </Button>
        </div>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('branch.closuresTitle')}</h2>
        <p className={styles.hint}>{t('branch.closuresHint')}</p>
        {draft.closures.length === 0 ? (
          <p className={styles.hint}>{t('branch.closuresEmpty')}</p>
        ) : (
          <ul className={styles.closures}>
            {draft.closures.map((closure) => (
              <li key={closure.id} className={styles.closure}>
                <span className={styles.closureRange}>{closureRange(closure)}</span>
                <span className={styles.closureReason}>
                  {ar ? closure.reasonAr : closure.reasonEn}
                </span>
              </li>
            ))}
          </ul>
        )}
        <div>
          <LinkButton href="/hours/" variant="secondary">{t('branch.manageClosures')}</LinkButton>
        </div>
      </section>

      {state.error ? (
        <p className={styles.error} role="alert">{t(`branch.error.${state.error}`)}</p>
      ) : null}
      <div className={styles.footer}>
        <span className={styles.footerNote}>{footerNote()}</span>
        <Button onClick={() => void state.save()} disabled={!state.dirty || state.saving}>
          {state.saving ? t('branch.saving') : t('branch.save')}
        </Button>
      </div>
    </div>
  );
}
