// The demo list for the Admins screen, in the shape admin_admins_list() returns.
// It is what a build without Supabase shows, and what the screen shows when the
// invite function is not deployed: the same rows a real project would have, with
// one invite still waiting on its first sign-in.
import type { AdminRow } from '../domain/admins';

export const DEMO_ADMINS: ReadonlyArray<AdminRow> = [
  {
    userId: 'demo-admin',
    email: 'owner@marketak.test',
    // A neutral owner name: this row ends up in screenshots, and the account
    // owner's own name does not belong on a fabricated admin list.
    displayName: 'Nour Hassan',
    status: 'approved',
    requestedAt: '2026-12-01T09:00:00.000Z',
    decidedAt: '2026-12-01T09:00:00.000Z',
    lastSignInAt: '2026-12-14T18:20:00.000Z',
  },
  {
    userId: 'demo-admin-2',
    email: 'ops@marketak.test',
    displayName: 'Mona Adel',
    status: 'approved',
    requestedAt: '2026-12-10T11:30:00.000Z',
    decidedAt: '2026-12-10T11:30:00.000Z',
    // invited and never signed in: the screen shows the pending state
    lastSignInAt: null,
  },
  {
    userId: 'demo-admin-3',
    email: 'tarek@marketak.test',
    displayName: 'Tarek Sami',
    status: 'approved',
    requestedAt: '2026-12-08T07:15:00.000Z',
    decidedAt: '2026-12-08T07:15:00.000Z',
    lastSignInAt: '2026-12-13T20:05:00.000Z',
  },
  {
    userId: 'demo-admin-4',
    email: 'hala@marketak.test',
    displayName: 'Hala Nabil',
    status: 'revoked',
    requestedAt: '2026-12-05T10:00:00.000Z',
    decidedAt: '2026-12-11T16:40:00.000Z',
    lastSignInAt: '2026-12-06T08:30:00.000Z',
  },
];
