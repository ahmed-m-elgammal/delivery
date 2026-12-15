'use client';

// Admin admins: who holds the admin role, and the invite that adds the next one.
// The role write is grant_admin() (0192); the account is created by the
// invite-admin edge function, because that needs a key a browser must not hold.
//
// A build whose project has no invite function still shows the list: it renders
// the demo rows and says so in one line, so the screen is a screen instead of an
// apology. The live list and the invite stay behind the flag.
import { useState } from 'react';
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { IconPlus } from '@/components/ui/icons';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { AdminsView } from '@/features/admin-admins/presentation/components/AdminsView';
import { demoAdminsState } from '@/features/admin-admins/presentation/demo-admins-state';
import { adminInviteEnabled } from '@/features/admin-admins/domain/feature-flag';
import { useAdminAdmins } from '@/features/admin-admins/presentation/useAdminAdmins';
import { useI18n } from '@/i18n';

export default function AdminAdminsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const live = useAdminAdmins(adminInviteEnabled);
  // The screen's one action opens the sheet the view owns; the header holds it
  // so it stays reachable while the list scrolls.
  const [inviting, setInviting] = useState(false);
  const state = adminInviteEnabled ? live : demoAdminsState();

  return (
    <AdminShell activeKey="admins" onSignOut={session.signOut} fixture={!adminInviteEnabled}>
      <AdminTopBar
        title={t('admin.admins.title')}
        subtitle={t('admin.admins.subtitle')}
        session={session}
        actions={
          adminInviteEnabled ? (
            <Button onClick={() => setInviting(true)} aria-expanded={inviting}>
              <IconPlus size="sm" />
              {t('admin.admins.inviteTitle')}
            </Button>
          ) : undefined
        }
      />
      <AdminsView
        state={state}
        inviting={adminInviteEnabled && inviting}
        onCloseInvite={() => setInviting(false)}
        notice={
          adminInviteEnabled ? null : (
            <Callout tone="info" title={t('admin.admins.notInThisBuild')}>
              {t('admin.admins.notInThisBuildHint')} {t('admin.admins.demoRows')}
            </Callout>
          )
        }
      />
    </AdminShell>
  );
}
