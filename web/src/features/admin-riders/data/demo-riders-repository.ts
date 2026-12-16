// Demo build, no backend: a small queue so the screen can be seen doing its
// job. One request waiting for an answer, two approved riders holding cash, one
// tied to a vendor, and one whose driver mode was taken away. Nothing leaves the
// browser, and a decision moves the row the way the server would.
import { MoneyError } from '../../admin-money/domain/money-error.ts';
import { demoReadDenied, demoReadFailed } from '../../../lib/demo-fail.ts';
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

const riders: AdminRider[] = [
  rider('r1', 'هدى مصطفى', 'hoda.rider@example.test', '+201000000031', 'requested', 0, {
    requestedAt: '2026-12-15T09:12:00+00:00',
  }),
  rider('r2', 'محمود سالم', 'mahmoud@example.test', '+201000000032', 'approved', 48500, {
    isOnline: true,
    vendorId: 'v1',
    vendorNameAr: 'أبو طارق',
    vendorNameEn: 'Abu Tarek',
  }),
  rider('r3', 'كريم عادل', 'karim.rider@example.test', '+201000000033', 'approved', 9500),
  rider('r4', 'يوسف سمير', 'youssef@example.test', '+201000000034', 'approved', 0, { isOnline: true }),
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
};
