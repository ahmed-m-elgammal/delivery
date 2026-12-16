'use client';

// The invite, as the body of the side sheet: one address, one commit button in
// the sheet's footer. The edge function does the work, so this form never needs
// a key and never creates anything itself.
//
// When the address already belongs to a login, the same sheet asks before it
// promotes that account: a typo that lands on a customer's address must not be
// one click away from making them an admin.
import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatDate, localDay } from '@/lib/format';
import type { AdminAdminsState } from '../useAdminAdmins';
import { isolate } from '../bidi';
import styles from './admins.module.css';

export function InviteAdminForm({
  state,
  onDone,
}: {
  state: AdminAdminsState;
  /** The invite landed: the screen closes the sheet and says so in its own line. */
  onDone: () => void;
}) {
  const { t, locale } = useI18n();
  const [email, setEmail] = useState('');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (await state.invite(email)) {
      setEmail('');
      onDone();
    }
  };

  const confirmGrant = async () => {
    if (await state.confirmInvite()) {
      setEmail('');
      onDone();
    }
  };

  const badEmail = state.failure === 'badEmail';
  const otherFailure = state.failure && !badEmail ? state.failure : null;
  const confirm = state.confirm;
  const who = confirm ? (confirm.name ?? confirm.email) : '';

  return (
    <form
      id="admin-invite-form"
      className={styles.form}
      onSubmit={submit}
      // the screen says what is wrong with the address in its own words, in the
      // reader's language; the browser's own bubble would speak English only
      noValidate
      aria-label={t('admin.admins.inviteTitle')}
    >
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

      {confirm ? (
        <>
          <Callout tone="warning" title={t('admin.admins.confirmTitle')}>
            <span className={styles.confirmBody}>
              {t(
                confirm.alreadyAdmin ? 'admin.admins.confirmAlreadyAdmin' : 'admin.admins.confirmBody',
                { name: isolate(who), email: isolate(confirm.email) },
              )}
            </span>
            <span className={styles.confirmMeta}>
              {confirm.neverSignedIn
                ? confirm.createdAt
                  ? t('admin.admins.confirmNeverUsed', {
                      date: formatDate(localDay(confirm.createdAt), locale),
                    })
                  : t('admin.admins.confirmNeverUsedNoDate')
                : confirm.createdAt
                  ? t('admin.admins.confirmCreated', {
                      date: formatDate(localDay(confirm.createdAt), locale),
                    })
                  : null}
            </span>
          </Callout>
          <div className={styles.confirmActions}>
            {/* a login nobody has ever used cannot be granted from here, so the
                button that would try is not shown: the way forward is the invite
                that is already out */}
            {confirm.neverSignedIn ? null : (
              <Button type="button" variant="tonal" disabled={state.working} onClick={confirmGrant}>
                {t('admin.admins.confirmAction')}
              </Button>
            )}
            <Button type="button" variant="secondary" onClick={state.cancelConfirm}>
              {t('admin.admins.confirmCancel')}
            </Button>
          </div>
        </>
      ) : null}

      {otherFailure ? (
        <Callout tone="danger">{t(`admin.admins.failure.${otherFailure}`)}</Callout>
      ) : null}

      <div className={styles.sheetFoot}>
        <Button type="submit" disabled={state.working || confirm !== null}>
          {state.working ? t('admin.admins.inviting') : t('admin.admins.inviteAction')}
        </Button>
      </div>
    </form>
  );
}
