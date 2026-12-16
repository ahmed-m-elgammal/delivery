import type { AdminRow } from '../domain/admins';
import type { AdminAdminsRepository } from '../domain/admins-repository';
import { DEMO_ADMINS } from './demo-admins';

const ADMINS: AdminRow[] = [...DEMO_ADMINS];

// The demo mirrors the function's two steps: an address that is already in the
// list comes back as the question, anything else is invited and granted. That
// way the confirmation can be seen on a screen, not only in a test.
export const adminAdminsRepository: AdminAdminsRepository = {
  list: () => Promise.resolve(ADMINS),
  invite: (email, confirmUserId) => {
    const known = confirmUserId ? undefined : ADMINS.find((admin) => admin.email === email.trim());
    if (known) {
      return Promise.resolve({
        kind: 'confirm',
        email: email.trim(),
        userId: known.userId,
        name: known.displayName,
        alreadyAdmin: known.status === 'approved',
        createdAt: known.requestedAt,
        neverSignedIn: known.lastSignInAt === null,
      });
    }
    return Promise.resolve({ kind: 'granted', email, invited: true, alreadyAdmin: false });
  },
};
