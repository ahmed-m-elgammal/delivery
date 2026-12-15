'use client';

import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconShield } from '@/components/ui/icons';
import { Pill, type Tone } from '@/components/ui/Pill';
import { Skeleton } from '@/components/ui/Skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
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
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    // A session that is not an admin's cannot be fixed by trying again, so it
    // gets its own sentence and no Retry button.
    return (
      <div className={layout.page}>
        {state.refused ? (
          <EmptyState
            title={t('admin.admins.refusedTitle')}
            hint={t('admin.admins.refusedHint')}
          />
        ) : (
          <EmptyState
            title={t('admin.admins.error')}
            hint={t('admin.admins.errorHint')}
            action={
              <Button variant="secondary" onClick={state.reload}>
                {t('common.retry')}
              </Button>
            }
          />
        )}
      </div>
    );
  }

  const nameOf = (admin: AdminRow) => admin.displayName ?? admin.email ?? t('admin.admins.noName');

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}

      <InviteAdminForm state={state} />

      {state.admins.length === 0 ? (
        <EmptyState
          icon={<IconShield size="md" />}
          title={t('admin.admins.empty')}
          hint={t('admin.admins.emptyHint')}
        />
      ) : (
        <section className={styles.listSection}>
          <h2 className={styles.heading}>{t('admin.admins.listTitle')}</h2>
          <Table plain label={t('admin.admins.listTitle')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.admins.tableWho')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.admins.tableStatus')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.admins.since')}</TableHeaderCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {state.admins.map((admin) => (
                <TableRow key={admin.userId}>
                  <TableCell wrap>
                    <span className={styles.identity}>
                      <span className={styles.name}>{nameOf(admin)}</span>
                      {admin.displayName && admin.email ? (
                        // the address keeps its own left-to-right reading, and the
                        // outer span keeps it on the row's start side in Arabic
                        <span className={styles.meta}>
                          <span dir="ltr">{admin.email}</span>
                        </span>
                      ) : null}
                    </span>
                  </TableCell>
                  <TableCell>
                    <span className={styles.pills}>
                      <Pill tone={STATUS_TONE[admin.status]} dot>
                        {t(`admin.admins.status.${admin.status}`)}
                      </Pill>
                      {invitePending(admin) ? (
                        <Pill tone="warning" dot>{t('admin.admins.pending')}</Pill>
                      ) : null}
                    </span>
                  </TableCell>
                  <TableCell muted>
                    {admin.decidedAt
                      ? formatDate(localDay(admin.decidedAt), locale)
                      : t('admin.admins.notDecided')}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </section>
      )}
    </div>
  );
}
