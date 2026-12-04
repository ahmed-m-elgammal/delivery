'use client';

// Set a new password after the emailed reset link (the link opens a session).
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useNewPassword } from '@/features/auth/presentation/useNewPassword';
import styles from '@/features/auth/presentation/components/login.module.css';
import { useI18n } from '@/i18n';

export default function ResetPasswordPage() {
  const { t } = useI18n();
  const state = useNewPassword();

  return (
    <main className={styles.page}>
      <section className={styles.formPanel}>
        <div className={styles.formBody}>
          <header className={styles.formHeader}>
            <h1 className={styles.formTitle}>{t('reset.title')}</h1>
          </header>
          {state.done ? (
            <>
              <p role="status">{t('reset.done')}</p>
              <Button block onClick={() => window.location.assign('/')}>
                {t('reset.continue')}
              </Button>
            </>
          ) : (
            <form
              className={styles.form}
              onSubmit={(event) => {
                event.preventDefault();
                void state.submit();
              }}
            >
              <TextField label={t('reset.newPassword')} type="password" autoComplete="new-password"
                value={state.password} onChange={(event) => state.setPassword(event.target.value)} />
              <TextField label={t('reset.confirm')} type="password" autoComplete="new-password"
                value={state.confirm} onChange={(event) => state.setConfirm(event.target.value)} />
              {state.errorKey ? (
                <p className={styles.formError} role="alert">{t(state.errorKey)}</p>
              ) : null}
              <Button type="submit" block disabled={state.submitting}>{t('reset.submit')}</Button>
            </form>
          )}
        </div>
      </section>
    </main>
  );
}
