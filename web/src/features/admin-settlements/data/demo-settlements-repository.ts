// Demo build, no backend: a few accounts so the screen can be seen and tried.
// A settlement lowers the balance and adds one entry, never past the balance,
// the same rule the server holds. Nothing leaves the browser.
import type { AccountStatement, AccountType, SettlementAccount, StatementEntry } from '../domain/settlements.ts';
import type { SettlementsRepository } from './settlements-repository.ts';
import { MoneyError } from '../../admin-money/domain/money-error.ts';
import { demoReadDenied, demoReadFailed } from '../../../lib/demo-fail.ts';

const DAY_MS = 86_400_000;
const ago = (days: number) => new Date(Date.now() - days * DAY_MS).toISOString();

const account = (id: string, ar: string, en: string, balance: number, settledDaysAgo: number | null): SettlementAccount => ({
  accountId: id,
  nameAr: ar,
  nameEn: en,
  balancePiasters: balance,
  lastSettledAt: settledDaysAgo === null ? null : ago(settledDaysAgo),
});

const accounts: Record<AccountType, SettlementAccount[]> = {
  rider: [
    account('r1', 'محمود سالم', 'Mahmoud Salem', 48500, 2),
    account('r2', 'أحمد فتحي', 'Ahmed Fathy', 21000, 1),
    account('r3', 'كريم عادل', 'Karim Adel', 9500, 4),
    // the company owes him: his cut came out higher than the cash he collected
    account('r5', 'مصطفى كامل', 'Mostafa Kamel', -7500, 3),
    account('r4', 'يوسف سمير', 'Youssef Samir', 0, 0),
  ],
  vendor: [
    account('v1', 'أبو طارق', 'Abu Tarek', 132000, 3),
    account('v2', 'بيتزا كورنر', 'Pizza Corner', 76500, 5),
    account('v3', 'ماركت السلام', 'El Salam Market', 18000, null),
  ],
};
const entries = new Map<string, StatementEntry[]>();
let nextId = 100;

export const demoSettlementsRepository: SettlementsRepository = {
  async accounts(type) {
    // a refusal, not a broken read: the screen has its own line for this, and a
    // state nobody can see is a state that ships with the wrong words in it
    if (demoReadDenied()) throw new MoneyError('notAdmin');
    if (demoReadFailed('settlements.accounts')) throw new Error('demo read failed');
    return accounts[type].map((row) => ({ ...row }));
  },
  async statement(type, accountId): Promise<AccountStatement> {
    // the demo holds one flat history: no window, so no movement and no second
    // page, and the balance it shows is the all-time one the screen settles on
    const row = accounts[type].find((candidate) => candidate.accountId === accountId);
    return {
      balancePiasters: row?.balancePiasters ?? 0,
      movementPiasters: null,
      hasMore: false,
      rows: entries.get(accountId) ?? [],
    };
  },
  async settle(type, accountId, piasters, note) {
    const row = accounts[type].find((candidate) => candidate.accountId === accountId);
    if (!row || piasters <= 0 || piasters > row.balancePiasters) throw new Error('settle:exceeds_balance');
    row.balancePiasters -= piasters;
    row.lastSettledAt = new Date().toISOString();
    const entry: StatementEntry = {
      id: (nextId += 1),
      entryType: 'settlement',
      amountPiasters: -piasters,
      note,
      at: row.lastSettledAt,
      orderCode: null,
    };
    entries.set(accountId, [entry, ...(entries.get(accountId) ?? [])]);
  },
  // 0103's direction, demoed the same way: the payout walks a negative balance
  // back to zero and adds one positive settlement row. The method is named on
  // the way in and the demo keeps no place to show it.
  async payout(accountId, piasters, _method, note) {
    const row = accounts.rider.find((candidate) => candidate.accountId === accountId);
    if (!row || piasters <= 0 || piasters > -row.balancePiasters) throw new Error('payout:exceeds_balance');
    row.balancePiasters += piasters;
    row.lastSettledAt = new Date().toISOString();
    const entry: StatementEntry = {
      id: (nextId += 1),
      entryType: 'settlement',
      amountPiasters: piasters,
      note,
      at: row.lastSettledAt,
      orderCode: null,
    };
    entries.set(accountId, [entry, ...(entries.get(accountId) ?? [])]);
  },
};
