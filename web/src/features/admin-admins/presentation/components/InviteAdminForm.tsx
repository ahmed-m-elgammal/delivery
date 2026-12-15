'use client';

import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatDate, localDay } from '@/lib/format';
import type { AdminAdminsState } from '../useAdminAdmins';
import styles from './admins.module.css';

/**
 * The invite: one address and a button. The edge function does the work, so this
 * form never needs a key and never creates anything itself.
 *
 * When the address already belongs to a login, the same panel asks before it
 * promotes that account: a typo that lands on a customer's address must not be
 * one click away from making them an admin.
 */
export function InviteAdminForm({ state }: { state: AdminAdminsState }) {
  const { t, locale } = useI18n();
  const [email, setEmail] = useState('');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (await state.invite(email)) setEmail('');
  };

  const confirmGrant = async () => {
    if (await state.confirmInvite()) setEmail('');
  };

  const badEmail = state.failure === 'badEmail';
  const otherFailure = state.failure && !badEmail ? state.failure : null;
  const confirm = state.confirm;
  const who = confirm ? (confirm.name ?? confirm.email) : '';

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
        <Button type="submit" disabled={state.working || confirm !== null}>
          {state.working ? t('admin.admins.inviting') : t('admin.admins.inviteAction')}
        </Button>
      </div>

      {confirm ? (
        <div
          className={styles.confirm}
          role="alertdialog"
          aria-labelledby="admin-confirm-title"
          aria-describedby="admin-confirm-body"
        >
          <h3 className={styles.confirmTitle} id="admin-confirm-title">
            {t('admin.admins.confirmTitle')}
          </h3>
          {confirm.neverSignedIn ? (
            <p className={styles.confirmMeta}>
              {confirm.createdAt
                ? t('admin.admins.confirmNeverUsed', {
                    date: formatDate(localDay(confirm.createdAt), locale),
                  })
                : t('admin.admins.confirmNeverUsedNoDate')}
            </p>
          ) : confirm.createdAt ? (
            <p className={styles.confirmMeta}>
              {t('admin.admins.confirmCreated', {
                date: formatDate(localDay(confirm.createdAt), locale),
              })}
            </p>
          ) : null}
          <p className={styles.confirmBody} id="admin-confirm-body">
            {t(
              confirm.alreadyAdmin
                ? 'admin.admins.confirmAlreadyAdmin'
                : 'admin.admins.confirmBody',
              { name: who, email: confirm.email },
            )}
          </p>
          <div className={styles.confirmActions}>
            {/* a login nobody has ever used cannot be granted from here, so the
                button that would try is not shown: the way forward is the invite
                that is already out */}
            {confirm.neverSignedIn ? null : (
              <Button type="button" disabled={state.working} onClick={confirmGrant}>
                {t('admin.admins.confirmAction')}
              </Button>
            )}
            <Button type="button" variant="secondary" onClick={state.cancelConfirm}>
              {t('admin.admins.confirmCancel')}
            </Button>
          </div>
        </div>
      ) : null}

      {otherFailure ? (
        <p className={styles.error} role="alert">
          {t(`admin.admins.failure.${otherFailure}`)}
        </p>
      ) : null}
      {state.invited ? (
        <p className={styles.success} role="status">
          {t(
            state.invited.alreadyAdmin
              ? 'admin.admins.alreadyAdmin'
              : state.invited.invited
                ? 'admin.admins.sent'
                : 'admin.admins.sentExisting',
            { email: state.invited.email },
          )}
        </p>
      ) : null}
    </form>
  );
}
