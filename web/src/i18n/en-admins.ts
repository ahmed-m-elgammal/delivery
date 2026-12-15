// English copy for the admins screen (/admin/admins/). Mirrors ar-admins.ts
// (AGENTS.md rule 2).
export const enAdmins: Record<string, string> = {
  'admin.nav.admins': 'Admins',

  'admin.admins.title': 'Admins',
  'admin.admins.subtitle':
    'Who can open this dashboard. An invite emails them and gives them the role on the spot.',
  'admin.admins.inviteTitle': 'Invite an admin',
  'admin.admins.inviteHint':
    'Any address is fine: admins and vendors are staff, not customers. They get an invite to set a password.',
  'admin.admins.emailLabel': 'Their email',
  'admin.admins.emailPlaceholder': 'name@example.com',
  'admin.admins.inviteAction': 'Send the invite',
  'admin.admins.inviting': 'Sending…',
  'admin.admins.sent': 'Invite sent to {email}, and the admin role is on.',
  'admin.admins.sentExisting': '{email} already had a login, so no invite was needed. The admin role is on.',

  'admin.admins.listTitle': 'Who is an admin',
  'admin.admins.empty': 'No admins yet.',
  'admin.admins.emptyHint': 'The first one is made by hand; every one after that is invited here.',
  'admin.admins.since': 'Admin since',
  'admin.admins.notDecided': 'Not approved yet',
  'admin.admins.noName': 'No name',
  'admin.admins.error': 'The admins did not load.',
  'admin.admins.errorHint': 'Check the connection and try again.',

  'admin.admins.status.approved': 'Approved',
  'admin.admins.status.requested': 'Requested',
  'admin.admins.status.rejected': 'Rejected',
  'admin.admins.status.revoked': 'Revoked',

  'admin.admins.failure.badEmail': 'That does not look like an email address.',
  'admin.admins.failure.notAllowed': 'Inviting an admin needs an approved admin account.',
  'admin.admins.failure.inviteFailed': 'The invite did not go, and nothing changed. Try again.',
  'admin.admins.failure.noLogin':
    'The invite is out, but that address has no profile yet. Ask them to sign in once, then invite again.',
  'admin.admins.failure.grantFailed': 'The invite is out but the role was not granted. Try again.',
  'admin.admins.failure.failed': 'Something went wrong. Try again.',
};
