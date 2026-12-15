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
  },
  {
    userId: 'demo-admin-2',
    email: 'ops@marketak.test',
    displayName: 'Ops',
    status: 'approved',
    requestedAt: '2026-12-10T11:30:00.000Z',
    decidedAt: '2026-12-10T11:30:00.000Z',
  },
];

export const adminAdminsRepository: AdminAdminsRepository = {
  list: () => Promise.resolve(ADMINS),
  invite: (email) => Promise.resolve({ email, invited: true }),
};
