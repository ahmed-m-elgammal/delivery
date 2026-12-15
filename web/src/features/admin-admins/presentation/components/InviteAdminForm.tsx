'use client';

import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { AdminAdminsState } from '../useAdminAdmins';
import styles from './admins.module.css';

/**
 * The invite: one address and a button. The edge function does the work, so this
 * form never needs a key and never creates anything itself.
 */
export function InviteAdminForm({ state }: { state: AdminAdminsState }) {
  const { t } = useI18n();
  const [email, setEmail] = useState('');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (await state.invite(email)) setEmail('');
  };

  const badEmail = state.failure === 'badEmail';
  const otherFailure = state.failure && !badEmail ? state.failure : null;

  return (
    <form
      id="admin-invite-panel"
      className={styles.form}
      onSubmit={submit}
      // the screen says what is wrong with the address in its own words, in the
      // reader's language; the browser's own bubble would speak English only
      noValidate
      aria-label={t('admin.admins.inviteTitle')}
    >
      <h2 className={styles.heading}>{t('admin.admins.inviteTitle')}</h2>
      <p className={styles.note}>{t('admin.admins.inviteHint')}</p>
      <div className={styles.inviteRow}>
        <div className={styles.emailField}>
          <TextField
            label={t('admin.admins.emailLabel')}
            name="email"
            type="email"
            dir="ltr"
            autoComplete="off"
            placeholder={t('admin.admins.emailPlaceholder')}
            value={email}
            error={badEmail ? t('admin.admins.failure.badEmail') : null}
            onChange={(event) => setEmail(event.target.value)}
          />
        </div>
        <Button type="submit" disabled={state.working}>
          {state.working ? t('admin.admins.inviting') : t('admin.admins.inviteAction')}
        </Button>
      </div>
      {otherFailure ? (
        <p className={styles.error} role="alert">
          {t(`admin.admins.failure.${otherFailure}`)}
        </p>
      ) : null}
      {state.invited ? (
        <p className={styles.success} role="status">
          {t(state.invited.invited ? 'admin.admins.sent' : 'admin.admins.sentExisting', {
            email: state.invited.email,
          })}
        </p>
      ) : null}
    </form>
  );
}
