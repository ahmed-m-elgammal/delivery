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

  'admin.admins.tableWho': 'Admin',
  'admin.admins.tableStatus': 'Status',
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
    'The invite went out, but the role is not on: that login has not been used yet. Ask them to sign in once, then invite again.',
  'admin.admins.failure.grantFailed': 'The invite is out but the role was not granted. Try again.',
  'admin.admins.failure.failed': 'Something went wrong. Try again.',
  'admin.admins.failure.rateLimited':
    'The mail service on this project refused to send: it allows a couple of invites an hour. Nothing was granted. Try later, or use an address that already has a login.',
  'admin.admins.failure.addressNotAuthorized':
    'The mail service on this project will not deliver to that address at all. Until it can send anywhere, only addresses on the project team can be invited.',
  'admin.admins.confirmNeverUsedNoDate': 'That login has never been used. That is not someone who has this address yet.',
  'admin.admins.failure.neverSignedIn': 'That login has never been used. Ask them to sign in once, then invite again.',
  'admin.admins.confirmNeverUsed': 'Created {date} and never signed in. That is not someone who has used this address yet.',
  'admin.admins.confirmCreated': 'Created {date}.',
  'admin.admins.notInThisBuild': 'Admin invites are not switched on in this build.',
  'admin.admins.notInThisBuildHint': 'The invite screen needs its edge function deployed to this project.',
  'admin.admins.failure.sessionExpired': 'Your session ended. Sign in again, then invite.',
  'admin.admins.failure.changed': 'That address and that account no longer match. Start again.',
  'admin.admins.refusedTitle': 'This screen is for admins.',
  'admin.admins.refusedHint': 'The session you are signed in with does not hold the admin role. Sign in with an admin account.',
  'admin.admins.pending': 'Invite pending',
  'admin.admins.confirmTitle': 'This address already has a login',
  'admin.admins.confirmBody': '{name} already has a login ({email}). Make that account an admin?',
  'admin.admins.confirmAlreadyAdmin': '{name} is already an admin ({email}). Grant the role again anyway?',
  'admin.admins.confirmAction': 'Yes, make them an admin',
  'admin.admins.confirmCancel': 'No, leave it',
  'admin.admins.alreadyAdmin': '{email} was already an admin. Nothing changed.',
};
