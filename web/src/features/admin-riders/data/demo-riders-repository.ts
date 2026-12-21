// Demo build, no backend: a small queue so the screen can be seen doing its
// job. One request waiting for an answer, two approved riders holding cash, one
// tied to a vendor, and one whose driver mode was taken away. Nothing leaves the
// browser, and a decision moves the row the way the server would.
import { MoneyError } from '../../admin-money/domain/money-error.ts';
import { demoReadDenied, demoReadFailed } from '../../../lib/demo-fail.ts';
import type { RoleCode } from '../domain/role-codes.ts';
import type { AdminRider, RiderDecision, RiderVendorOption } from '../domain/riders.ts';
import type { RidersRepository } from './riders-repository.ts';

const VENDORS: RiderVendorOption[] = [
  { id: 'v1', nameAr: 'أبو طارق', nameEn: 'Abu Tarek' },
  { id: 'v2', nameAr: 'بيتزا كورنر', nameEn: 'Pizza Corner' },
  { id: 'v3', nameAr: 'ماركت السلام', nameEn: 'El Salam Market' },
];

const rider = (
  userId: string,
  name: string,
  email: string,
  phone: string,
  status: AdminRider['status'],
  owesPiasters: number,
  over: Partial<AdminRider> = {},
): AdminRider => ({
  userId,
  name,
  email,
  phone,
  status,
  decisionRevision: 'rev-0001',
  vendorId: null,
  vendorNameAr: '',
  vendorNameEn: '',
  isOnline: false,
  owesPiasters,
  ...over,
});

/** Two codes so the card shows a live one and a used-up one. */
const codes: RoleCode[] = [
  {
    id: 'c-1',
    code: 'RIDERS2026',
    maxUses: 10,
    usedCount: 3,
    expiresAt: new Date(Date.now() + 5 * 24 * 60 * 60 * 1000).toISOString(),
    revokedAt: null,
    note: 'Launch riders',
    createdAt: new Date(Date.now() - 2 * 24 * 60 * 60 * 1000).toISOString(),
    createdBy: 'You',
    redemptions: [
      { name: 'محمود سالم', email: 'mahmoud@example.test', redeemedAt: '2026-12-15T09:12:00+00:00' },
      { name: 'كريم عادل', email: 'karim.rider@example.test', redeemedAt: '2026-12-15T10:40:00+00:00' },
      { name: 'يوسف سمير', email: 'youssef@example.test', redeemedAt: '2026-12-16T08:02:00+00:00' },
    ],
  },
  {
    id: 'c-2',
    code: 'OLDCODE123',
    maxUses: 1,
    usedCount: 1,
    expiresAt: new Date(Date.now() + 2 * 24 * 60 * 60 * 1000).toISOString(),
    revokedAt: null,
    note: null,
    createdAt: new Date(Date.now() - 9 * 24 * 60 * 60 * 1000).toISOString(),
    createdBy: 'You',
    redemptions: [
      { name: 'هدى مصطفى', email: 'hoda.rider@example.test', redeemedAt: '2026-12-10T11:20:00+00:00' },
    ],
  },
];

const riders: AdminRider[] = [
  rider('r1', 'هدى مصطفى', 'hoda.rider@example.test', '+201000000031', 'requested', 0, {
    requestedAt: '2026-12-15T09:12:00+00:00',
  }),
  // the platform riders: their cash is the settlement accounts' cash, and the
  // demo keeps the same ids in both places
  rider('r2', 'محمود سالم', 'mahmoud@example.test', '+201000000032', 'approved', 48500, { isOnline: true }),
  rider('r3', 'كريم عادل', 'karim.rider@example.test', '+201000000033', 'approved', 9500),
  // a rider tied to a vendor takes only that vendor's orders, so he holds none
  // of Marketak's cash
  rider('r4', 'يوسف سمير', 'youssef@example.test', '+201000000034', 'approved', 0, {
    isOnline: true,
    vendorId: 'v1',
    vendorNameAr: 'أبو طارق',
    vendorNameEn: 'Abu Tarek',
  }),
  rider('r5', 'مصطفى كامل', 'mostafa.rider@example.test', '+201000000035', 'revoked', 0),
];

/** A decision moves the row and moves its revision with it, so a stale click on
 *  the same row is refused here exactly as the server refuses it. */
const NEXT: Record<RiderDecision, AdminRider['status']> = {
  approve: 'approved',
  reject: 'rejected',
  revoke: 'revoked',
  restore: 'approved',
};

let generation = 1;

export const demoRidersRepository: RidersRepository = {
  async list() {
    if (demoReadDenied()) throw new MoneyError('notAdmin');
    if (demoReadFailed('riders')) throw new Error('demo read failed');
    return riders.map((row) => ({ ...row }));
  },
  async vendors() {
    return VENDORS.map((row) => ({ ...row }));
  },
  async create(email) {
    if (!email.includes('@')) throw new MoneyError('invalidEmail');
    generation += 1;
    riders.unshift(
      rider(`r-new-${generation}`, '', email.trim(), '', 'requested', 0, {
        requestedAt: new Date().toISOString(),
        decisionRevision: `rev-000${generation}`,
      }),
    );
  },
  async decide(userId, decision, revision) {
    const row = riders.find((candidate) => candidate.userId === userId);
    if (!row) throw new MoneyError('notARider');
    if (row.decisionRevision !== revision) throw new MoneyError('requestChanged');
    generation += 1;
    row.status = NEXT[decision];
    row.decisionRevision = `rev-000${generation}`;
  },
  async link(userId, vendorId) {
    const row = riders.find((candidate) => candidate.userId === userId);
    if (!row) throw new MoneyError('notARider');
    const vendor = VENDORS.find((candidate) => candidate.id === vendorId) ?? null;
    row.vendorId = vendor?.id ?? null;
    row.vendorNameAr = vendor?.nameAr ?? '';
    row.vendorNameEn = vendor?.nameEn ?? '';
  },
  async codes() {
    if (demoReadDenied()) throw new MoneyError('notAdmin');
    if (demoReadFailed('codes')) throw new Error('demo read failed');
    return codes.map((row) => ({ ...row, redemptions: row.redemptions.map((r) => ({ ...r })) }));
  },
  async createCode(uses, expiresAt, note) {
    generation += 1;
    codes.unshift({
      id: `c-${generation}`,
      code: `DEMO${generation}CODE`.slice(0, 10).toUpperCase(),
      maxUses: uses,
      usedCount: 0,
      expiresAt,
      revokedAt: null,
      note: note.trim() === '' ? null : note.trim(),
      createdAt: new Date().toISOString(),
      createdBy: 'You',
      redemptions: [],
    });
  },
  async revokeCode(id) {
    const row = codes.find((candidate) => candidate.id === id);
    if (!row) throw new MoneyError('notARider');
    row.revokedAt = new Date().toISOString();
  },
};
