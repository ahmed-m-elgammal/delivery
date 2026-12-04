'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { LoginState } from '../useVendorLogin';
import styles from './login.module.css';

/** Asks for the email and sends the reset link. The answer is the same for any address. */
export function ForgotForm({ state }: { state: LoginState }) {
  const { t } = useI18n();
  return (
    <form
      className={styles.form}
      onSubmit={(event) => {
        event.preventDefault();
        void state.sendReset();
      }}
    >
      <p className={styles.formSubtitle}>{t('login.forgotHint')}</p>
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
      {state.errorKey ? (
        <p className={styles.formError} role="alert">
          {t(state.errorKey)}
        </p>
      ) : null}
      {state.resetSent ? <p role="status">{t('login.forgotSent')}</p> : null}
      <Button type="submit" block disabled={state.submitting}>
        {t('login.forgotSend')}
      </Button>
      <button type="button" className={styles.linkButton} onClick={state.closeForgot}>
        {t('login.forgotBack')}
      </button>
    </form>
  );
}
