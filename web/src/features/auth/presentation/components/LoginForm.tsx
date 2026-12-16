'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { IconEye, IconEyeOff, IconGlobe } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { ForgotForm } from './ForgotForm';
import { loginCopy, type LoginVariant } from './login-copy';
import type { LoginState } from '../useVendorLogin';
import styles from './login.module.css';

export function LoginForm({ state, variant = 'vendor' }: { state: LoginState; variant?: LoginVariant }) {
  const { t, toggleLocale } = useI18n();
  const copy = loginCopy(variant);

  return (
    <section className={styles.formPanel}>
      <div className={styles.formTop}>
        <button
          type="button"
          className={styles.languageButton}
          onClick={toggleLocale}
          aria-label={t('common.switchLanguageLabel')}
        >
          <IconGlobe size="sm" />
          <span>{t('common.switchLanguage')}</span>
        </button>
      </div>

      <div className={styles.formBody}>
        <header className={styles.formHeader}>
          <h1 className={styles.formTitle}>{t(copy.title)}</h1>
          <p className={styles.formSubtitle}>{t(copy.subtitle)}</p>
        </header>

        {state.forgotOpen ? (
          <ForgotForm state={state} />
        ) : (
        <form
          className={styles.form}
          onSubmit={(event) => {
            event.preventDefault();
            void state.submit();
          }}
        >
          <TextField
            label={t('login.emailLabel')}
            placeholder={t('login.emailPlaceholder')}
            value={state.identifier}
            onChange={(event) => state.setIdentifier(event.target.value)}
            error={state.identifierErrorKey ? t(state.identifierErrorKey) : null}
            autoComplete="username"
            inputMode="email"
            dir="ltr"
          />

          <TextField
            label={t('login.passwordLabel')}
            placeholder={t('login.passwordPlaceholder')}
            type={state.showPassword ? 'text' : 'password'}
            value={state.password}
            onChange={(event) => state.setPassword(event.target.value)}
            error={state.passwordErrorKey ? t(state.passwordErrorKey) : null}
            autoComplete="current-password"
            trailing={
              <button
                type="button"
                className={styles.revealButton}
                onClick={state.toggleShowPassword}
                aria-label={state.showPassword ? t('login.hidePassword') : t('login.showPassword')}
              >
                {state.showPassword ? <IconEyeOff size="sm" /> : <IconEye size="sm" />}
              </button>
            }
          />

          {state.errorKey ? (
            <p className={styles.formError} role="alert">
              {t(state.errorKey)}
            </p>
          ) : null}

          <Button type="submit" block disabled={state.submitting}>
            {state.submitting ? t('login.submitting') : t('login.submit')}
          </Button>

          <span className={styles.forgotRow}>
            <button type="button" className={styles.linkButton} onClick={state.openForgot}>
              {t('login.forgot')}
            </button>
          </span>
        </form>
        )}

        <div className={styles.formNotes}>
          <p>{t(copy.accountNote)}</p>
          {state.demo ? <p className={styles.demoHint}>{t('login.demoHint')}</p> : null}
        </div>
      </div>
    </section>
  );
}
