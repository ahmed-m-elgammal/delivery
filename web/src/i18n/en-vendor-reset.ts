// The password an admin resets on a shop's owner login (en). Its own file so
// en-vendor-login.ts stays about making a login, not about changing one.
export const enVendorReset: Record<string, string> = {
  'admin.vendors.reset.action': 'Reset owner password',
  'admin.vendors.reset.hint':
    'Set a new password for the login this shop runs on. Nothing else about the shop changes.',
  'admin.vendors.reset.warning':
    'The password this shop uses now stops working the moment you set the new one. Anyone already signed in on the old one stays signed in until they sign out.',
  'admin.vendors.reset.confirm': 'Set the new password',
  'admin.vendors.reset.doneTitle': 'The new password is set',
  'admin.vendors.reset.doneBody':
    'The login below signs in with this password from now on. Nothing was emailed to anyone.',
  'admin.vendors.reset.doneNoEmail':
    'The new password for this shop login is below. Nothing was emailed to anyone.',
  'admin.vendors.reset.shownOnce':
    'Copy the password now: this panel is the last place it is shown, and it is stored nowhere.',
  'admin.vendors.reset.notInternal':
    "This login is on a real mailbox, not on marketak.internal. Treat it as someone's own account.",
  'admin.vendors.reset.failure.readFailed':
    'The login could not be read, so nothing is known about it yet. Nothing was changed.',
  'admin.vendors.reset.failure.notAllowed':
    'Resetting a password needs an approved admin account.',
  'admin.vendors.reset.failure.sessionExpired':
    'Your session ended. Sign in again, then try the reset.',
  'admin.vendors.reset.failure.noOwnerLogin':
    'This shop has no owner login yet. Make its login first, then reset it.',
  'admin.vendors.reset.failure.loginGone':
    'The owner login is gone from Authentication. Make the shop a new login.',
  'admin.vendors.reset.failure.noVendor': 'That shop is gone. Reload the screen.',
  'admin.vendors.reset.failure.badPassword':
    'The password needs letters and digits, and between 12 and 72 characters.',
  'admin.vendors.reset.failure.auditFailed':
    'The password was changed, but the audit trail did not record it. Try again so it is recorded.',
  'admin.vendors.reset.failure.notDeployed':
    'The password function is not on this project yet. Nothing was changed.',
  'admin.vendors.reset.failure.failed': 'The password was not changed. Try again.',
};
