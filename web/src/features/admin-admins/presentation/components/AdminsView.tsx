'use client';

import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { useI18n } from '@/i18n';
import { formatDate, localDay } from '@/lib/format';
import { invitePending, type AdminRow, type AdminStatus } from '../../domain/admins';
import type { AdminAdminsState } from '../useAdminAdmins';
import { InviteAdminForm } from './InviteAdminForm';
import styles from './admins.module.css';

const STATUS_TONE: Record<AdminStatus, Tone> = {
  approved: 'success',
  requested: 'warning',
  rejected: 'error',
  revoked: 'neutral',
};

/** Who holds the admin role, and the panel that adds the next one. */
export function AdminsView({ state }: { state: AdminAdminsState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    // A session that is not an admin's cannot be fixed by trying again, so it
    // gets its own sentence and no Retry button.
    return (
      <div className={styles.page}>
        {state.refused ? (
          <EmptyState
            title={t('admin.admins.refusedTitle')}
            hint={t('admin.admins.refusedHint')}
          />
        ) : (
          <>
            <EmptyState title={t('admin.admins.error')} hint={t('admin.admins.errorHint')} />
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          </>
        )}
      </div>
    );
  }

  const nameOf = (admin: AdminRow) => admin.displayName ?? admin.email ?? t('admin.admins.noName');

  return (
    <div className={styles.page}>
      <div className={styles.headerRow}>
        <p className={styles.note}>{t('admin.admins.subtitle')}</p>
        <Button variant="secondary" onClick={state.reload}>
          {t('common.refresh')}
        </Button>
      </div>

      {state.stale ? <AppStaleBanner /> : null}

      <InviteAdminForm state={state} />

      <h2 className={styles.heading}>{t('admin.admins.listTitle')}</h2>
      {state.admins.length === 0 ? (
        <EmptyState title={t('admin.admins.empty')} hint={t('admin.admins.emptyHint')} />
      ) : (
        <ul className={styles.list}>
          {state.admins.map((admin) => (
            <li key={admin.userId} className={styles.row}>
              <div className={styles.identity}>
                <span className={styles.name}>{nameOf(admin)}</span>
                {admin.displayName && admin.email ? (
                  // the address keeps its own left-to-right reading, and the
                  // outer span keeps it on the row's start side in Arabic
                  <span className={styles.meta}>
                    <span dir="ltr">{admin.email}</span>
                  </span>
                ) : null}
              </div>
              <div className={styles.pills}>
                <Pill tone={STATUS_TONE[admin.status]}>
                  {t(`admin.admins.status.${admin.status}`)}
                </Pill>
                {invitePending(admin) ? (
                  <Pill tone="warning">{t('admin.admins.pending')}</Pill>
                ) : null}
              </div>
              <dl className={styles.facts}>
                <div className={styles.fact}>
                  <dt>{t('admin.admins.since')}</dt>
                  <dd>
                    {admin.decidedAt
                      ? formatDate(localDay(admin.decidedAt), locale)
                      : t('admin.admins.notDecided')}
                  </dd>
                </div>
              </dl>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
