// The login a shop gets when an admin adds it: what the form shows before the
// admin confirms, and what it says after. Its own file so en-admin.ts stays
// under the line cap.
export const enVendorLogin: Record<string, string> = {
  'admin.vendors.login.hint':
    'The shop gets its own login now. The address and the password are below: read them out, or hand them over.',
  'admin.vendors.login.addressLabel': 'Login address',
  'admin.vendors.login.passwordLabel': 'Password',
  'admin.vendors.login.newPassword': 'New password',
  'admin.vendors.login.copy': 'Copy',
  'admin.vendors.login.copied': 'Copied',
  'admin.vendors.login.takenNote':
    'If another shop already has this address, a number is added to it.',
  'admin.vendors.login.existingLabel': 'Or link a login that already exists',
  'admin.vendors.login.existingHint': 'Leave it empty to make a new login for this shop.',
  'admin.vendors.login.existingNote':
    'This login is linked as the owner. No new login and no new password.',
  'admin.vendors.login.doneTitle': 'The shop and its login are ready',
  'admin.vendors.login.doneBody': '{email} signs in with this password. Nothing was emailed to anyone.',
  'admin.vendors.login.linkedTitle': 'The existing login is linked',
  'admin.vendors.login.linkedBody': '{email} now runs this shop.',
  'admin.vendors.login.draftNote': 'The shop stays a draft until you activate it.',
  'admin.vendors.login.shopAddedTitle': 'The shop was added, but its login was not',
  'admin.vendors.login.shopAddedBody':
    'The shop is a draft with no owner. Nothing else is lost: try the login again here.',
  'admin.vendors.login.retry': 'Try the login again',
  'admin.vendors.login.makeAction': 'Make its login',
  'admin.vendors.login.close': 'Close',
  'admin.vendors.login.failure.notAllowed': 'Making a shop login needs an approved admin account.',
  'admin.vendors.login.failure.sessionExpired':
    'Your session ended. Sign in again, then add the shop.',
  'admin.vendors.login.failure.badEmail': 'That does not look like an email address.',
  'admin.vendors.login.failure.badPassword': 'The password needs to be between 12 and 72 characters.',
  'admin.vendors.login.failure.ownerExists':
    'This shop already has an owner login. Open the shop to see it, or link that one there.',
  'admin.vendors.login.failure.noLogin':
    'No login holds that address. Check it, or leave the field empty to make a new one.',
  'admin.vendors.login.failure.noVendor': 'That shop is gone. Reload the list and add it again.',
  'admin.vendors.login.failure.noAddress':
    'Every address this name gives is taken. Change the English name and try again.',
  'admin.vendors.login.failure.createFailed':
    'The login was not made, and the shop has no owner. Try again.',
  'admin.vendors.login.failure.linkFailed':
    'The login was not linked, so it was taken back out. Nothing was left behind. Try again.',
  'admin.vendors.login.failure.loginKept':
    'The login {email} was made but not linked, and could not be removed. Delete it in Authentication, then try again.',
  'admin.vendors.login.failure.notDeployed':
    'The login function is not on this project yet. The shop was added; its login can be made once it is deployed.',
  'admin.vendors.login.failure.failed':
    'The login did not go through. The shop was added; try the login again.',
};
