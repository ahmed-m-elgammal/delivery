'use client';

// Who holds the admin role: three counts that say how the access stands, then
// one table of the people. The invite lives in a sheet, so the list keeps its
// place while an address is typed.
import type { ReactNode } from 'react';
import { Avatar } from '@/components/ui/Avatar';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconShield } from '@/components/ui/icons';
import { Pill, type Tone } from '@/components/ui/Pill';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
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
import { formatCount, formatDate, formatPlural, localDay } from '@/lib/format';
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

/** What the last invite did, in one sentence under a heading that names it. */
function sentBody(state: AdminAdminsState): string | null {
  if (!state.invited) return null;
  if (state.invited.alreadyAdmin) return 'admin.admins.alreadyAdminBody';
  return state.invited.invited ? 'admin.admins.sentBody' : 'admin.admins.sentExistingBody';
}

/** Who holds the admin role, and the sheet that adds the next one. */
export function AdminsView({
  state,
  inviting,
  onCloseInvite,
  notice,
}: {
  state: AdminAdminsState;
  /** The invite sheet is open. Its button lives in the header, the sheet here. */
  inviting: boolean;
  onCloseInvite: () => void;
  /** One line above the counts, for a build that shows the demo list. */
  notice?: ReactNode;
}) {
  const { t, locale } = useI18n();
  const count = (value: number) => formatCount(value, locale);

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={5} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    // A session that is not an admin's cannot be fixed by trying again, so it
    // gets its own sentence and no Retry button.
    return (
      <div className={layout.page}>
        {state.refused ? (
          <EmptyState title={t('admin.admins.refusedTitle')} hint={t('admin.admins.refusedHint')} />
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

  const withRole = state.admins.filter((admin) => admin.status === 'approved').length;
  const pending = state.admins.filter(invitePending).length;
  const withoutAccess = state.admins.length - withRole;
  const nameOf = (admin: AdminRow) => admin.displayName ?? admin.email ?? t('admin.admins.noName');
  const body = sentBody(state);

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}
      {notice}

      {body && state.invited ? (
        <Callout tone="success" title={t('admin.admins.sentTitle')}>
          <bdi>{state.invited.email}</bdi> — {t(body)}
        </Callout>
      ) : null}

      <StatRow columns={3}>
        <StatTile
          label={t('admin.admins.stat.withRole')}
          value={count(withRole)}
          hint={t('admin.admins.stat.withRoleHint')}
        />
        <StatTile
          label={t('admin.admins.stat.pending')}
          value={count(pending)}
          hint={t('admin.admins.stat.pendingHint')}
        />
        <StatTile
          label={t('admin.admins.stat.noAccess')}
          value={count(withoutAccess)}
          hint={t('admin.admins.stat.noAccessHint')}
        />
      </StatRow>

      {state.admins.length === 0 ? (
        <EmptyState
          icon={<IconShield size="md" />}
          title={t('admin.admins.empty')}
          hint={t('admin.admins.emptyHint')}
        />
      ) : (
        <section className={layout.section}>
          <div className={layout.sectionHead}>
            <div className={layout.sectionTitleWrap}>
              <h2 className={layout.sectionTitle}>{t('admin.admins.listTitle')}</h2>
              <span className={layout.sectionMeta}>
                {formatPlural(state.admins.length, locale, t, {
                  one: 'admin.admins.listMeta.one',
                  two: 'admin.admins.listMeta.two',
                  few: 'admin.admins.listMeta.few',
                  many: 'admin.admins.listMeta.many',
                })}
              </span>
            </div>
          </div>
          <Table plain label={t('admin.admins.listTitle')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.admins.tableWho')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.admins.tableStatus')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.admins.since')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.admins.tableSignedIn')}</TableHeaderCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {state.admins.map((admin) => (
                <TableRow key={admin.userId}>
                  <TableCell wrap>
                    <div className={styles.identity}>
                      <Avatar
                        label={nameOf(admin)}
                        name={nameOf(admin)}
                        seed={admin.userId}
                        size="sm"
                      />
                      <span className={styles.identityText}>
                        <span className={styles.name}>{nameOf(admin)}</span>
                        {admin.displayName && admin.email ? (
                          <span className={styles.meta}>
                            <bdi dir="ltr">{admin.email}</bdi>
                          </span>
                        ) : null}
                      </span>
                    </div>
                  </TableCell>
                  <TableCell>
                    <span className={styles.pills}>
                      <Pill tone={STATUS_TONE[admin.status]} dot>
                        {t(`admin.admins.status.${admin.status}`)}
                      </Pill>
                      {invitePending(admin) ? (
                        <Pill tone="neutral" dot>
                          {t('admin.admins.pending')}
                        </Pill>
                      ) : null}
                    </span>
                  </TableCell>
                  <TableCell muted>
                    {admin.decidedAt
                      ? formatDate(localDay(admin.decidedAt), locale)
                      : t('admin.admins.notDecided')}
                  </TableCell>
                  <TableCell muted>
                    {admin.lastSignInAt ? (
                      formatDate(localDay(admin.lastSignInAt), locale)
                    ) : (
                      // a slot that has never been filled reads as a hole, not
                      // as a warning: neutral, dashed, and the same size as a day
                      <span className={styles.emptySlot}>{t('admin.admins.neverSignedIn')}</span>
                    )}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </section>
      )}

      {inviting ? (
        <Sheet
          title={t('admin.admins.inviteTitle')}
          description={t('admin.admins.inviteHint')}
          onClose={onCloseInvite}
        >
          <InviteAdminForm state={state} onDone={onCloseInvite} />
        </Sheet>
      ) : null}
    </div>
  );
}
