import type { AdminRow } from '../domain/admins';
import type { AdminAdminsRepository } from '../domain/admins-repository';

const ADMINS: AdminRow[] = [
  {
    userId: 'demo-admin',
    email: 'owner@marketak.test',
    displayName: 'Ali Max',
    status: 'approved',
    requestedAt: '2026-12-01T09:00:00.000Z',
    decidedAt: '2026-12-01T09:00:00.000Z',
    lastSignInAt: '2026-12-14T18:20:00.000Z',
  },
  {
    userId: 'demo-admin-2',
    email: 'ops@marketak.test',
    displayName: 'Ops',
    status: 'approved',
    requestedAt: '2026-12-10T11:30:00.000Z',
    decidedAt: '2026-12-10T11:30:00.000Z',
    // invited and never signed in: the screen shows the pending pill
    lastSignInAt: null,
  },
];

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
