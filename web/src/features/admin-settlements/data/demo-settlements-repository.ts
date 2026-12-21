// Demo build, no backend: a few accounts so the screen can be seen and tried.
// A settlement lowers the balance and adds one entry, never past the balance,
// the same rule the server holds. Nothing leaves the browser.
import type { AccountStatement, AccountType, SettlementAccount, StatementEntry } from '../domain/settlements.ts';
import type { SettlementsRepository } from './settlements-repository.ts';
import { MoneyError } from '../../admin-money/domain/money-error.ts';
import { demoReadDenied, demoReadFailed } from '../../../lib/demo-fail.ts';
import { cairoToday } from '../../orders/domain/history.ts';

const DAY_MS = 86_400_000;
const ago = (days: number) => new Date(Date.now() - days * DAY_MS).toISOString();

const account = (id: string, ar: string, en: string, balance: number, settledDaysAgo: number | null): SettlementAccount => ({
  accountId: id,
  nameAr: ar,
  nameEn: en,
  balancePiasters: balance,
  lastSettledAt: settledDaysAgo === null ? null : ago(settledDaysAgo),
});

// A rider account's id is that rider's user id, the same key the riders screen
// holds, so both screens read one row per person. r6 is the case the two lists
// disagreed about: he holds Marketak's cash but has no row in the rider queue,
// so the queue alone could never name him.
const accounts: Record<AccountType, SettlementAccount[]> = {
  rider: [
    account('r2', 'محمود سالم', 'Mahmoud Salem', 48500, 2),
    account('r6', 'أحمد فتحي', 'Ahmed Fathy', 21000, 1),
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

/**
 * A short history so the statement is not empty on a fresh demo. Two entries on
 * yesterday's Cairo day and one today, so the day control has something to
 * choose between and the movement line has a real sum to show.
 */
const seeded = new Map<string, StatementEntry[]>();
function seededHistory(accountId: string): StatementEntry[] {
  if (!seeded.has(accountId)) {
    seeded.set(accountId, [
      { id: 3, entryType: 'rider_earning', amountPiasters: 1800, note: '', at: new Date(Date.now() - 3_600_000).toISOString(), orderCode: 'MK-1042' },
      { id: 2, entryType: 'cash_collected', amountPiasters: 12000, note: '', at: ago(1), orderCode: 'MK-1041' },
      { id: 1, entryType: 'settlement', amountPiasters: -5000, note: '', at: ago(1.1), orderCode: null },
    ]);
  }
  return seeded.get(accountId) ?? [];
}

/** The account's whole history, newest first, seeded rows and live ones together. */
function historyOf(accountId: string): StatementEntry[] {
  return [...seededHistory(accountId), ...(entries.get(accountId) ?? [])].sort((a, b) => b.id - a.id);
}

export const demoSettlementsRepository: SettlementsRepository = {
  async accounts(type) {
    // a refusal, not a broken read: the screen has its own line for this, and a
    // state nobody can see is a state that ships with the wrong words in it
    if (demoReadDenied()) throw new MoneyError('notAdmin');
    if (demoReadFailed('settlements.accounts')) throw new Error('demo read failed');
    return accounts[type].map((row) => ({ ...row }));
  },
  // The demo holds the same shape the server answers with: a window narrows the
  // rows and adds the window's own movement, while the balance stays all-time.
  async statement(type, accountId, limit, before, from = null, to = null): Promise<AccountStatement> {
    const row = accounts[type].find((candidate) => candidate.accountId === accountId);
    const all = historyOf(accountId);
    const inWindow = all.filter((entry) => {
      const day = cairoToday(Date.parse(entry.at));
      return (from === null || day >= from) && (to === null || day <= to);
    });
    const after = before === null ? inWindow : inWindow.filter((entry) => entry.id < before);
    const rows = after.slice(0, limit);
    const movementPiasters =
      from === null && to === null ? null : inWindow.reduce((sum, entry) => sum + entry.amountPiasters, 0);
    return {
      balancePiasters: row?.balancePiasters ?? 0,
      movementPiasters,
      hasMore: after.length > rows.length,
      rows,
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
