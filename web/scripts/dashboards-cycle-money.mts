// Riders and cash legs of the dashboards cycle (migration 0059), run by
// dashboards-cycle.mts with the same logins. They use the dashboards' own
// repositories. The cycle does not deliver an order, so the rider and vendor
// balances are normally zero: the settle happy path then prints PENDING and
// becomes a real assertion the day a balance exists. The refusals are always
// asserted. The rider it makes is the cycle customer's login, switched off and
// unlinked again at the end, so nothing stays active between runs.
import type { SupabaseClient } from '@supabase/supabase-js';
import { MoneyError } from '../src/features/admin-money/domain/money-error.ts';
import { createSupabaseRidersRepository } from '../src/features/admin-riders/data/riders-repository.ts';
import { createSupabaseSettlementsRepository } from '../src/features/admin-settlements/data/settlements-repository.ts';
import { createSupabasePayoutsRepository } from '../src/features/payouts/data/payouts-repository.ts';

export interface MoneyLegContext {
  admin: SupabaseClient;
  vendor: SupabaseClient;
  customer: SupabaseClient;
  vendorId: string;
  riderEmail: string;
  report: (step: string, ok: boolean, observed: string) => void;
  later: (step: string, why: string) => void;
}

const failureOf = (e: unknown) => (e instanceof MoneyError ? e.failure : `raw ${(e as Error).message}`);
const isMissing = (e: unknown) => /could not find the function|PGRST202|42883/i.test(String((e as Error)?.message ?? e));

export async function runMoneyLegs(ctx: MoneyLegContext): Promise<void> {
  const { report, later } = ctx;
  const riders = createSupabaseRidersRepository(ctx.admin);
  const cash = createSupabaseSettlementsRepository(ctx.admin);

  const probe = await riders.list().then(() => null, (e: unknown) => e);
  if (probe && isMissing(probe)) {
    later('14-19 riders and cash settlement', 'admin_riders_list is not applied on this project yet (0059)');
    return;
  }

  // 14. admin makes a rider from an email, links it to the cycle vendor
  let riderId = '';
  try {
    await riders.create(ctx.riderEmail, ctx.vendorId);
    const found = (await riders.list()).find((r) => r.email === ctx.riderEmail);
    riderId = found?.userId ?? '';
    report('14 admin makes a rider from an email and links it to a vendor',
      found?.status === 'approved' && found.vendorId === ctx.vendorId,
      `status ${found?.status ?? 'none'}, linked ${found?.vendorId === ctx.vendorId}`);
  } catch (e) {
    report('14 admin makes a rider from an email and links it to a vendor', false, `error ${failureOf(e)}`);
  }
  const unknown = await riders.create('nobody-cycle@marketak.test', null).then(() => 'created (BAD)', failureOf);
  report('15 an email nobody signed in with is refused', unknown === 'userNotFound', `result ${unknown}`);

  // 16. admin switches driver mode off and on again
  if (riderId) {
    await riders.decide(riderId, 'revoke').catch(() => undefined);
    const off = (await riders.list()).find((r) => r.userId === riderId);
    await riders.decide(riderId, 'approve').catch(() => undefined);
    const on = (await riders.list()).find((r) => r.userId === riderId);
    report('16 driver mode can be turned off and approved again',
      off?.status === 'revoked' && on?.status === 'approved' && !off.isOnline, `off ${off?.status}, back ${on?.status}`);
  }

  // 17. settlement rules, on a balance read from the server
  const balance = (await cash.accounts('vendor').catch(() => [])).find((a) => a.accountId === ctx.vendorId)?.balancePiasters ?? 0;
  const tooMuch = await cash.settle('vendor', ctx.vendorId, balance + 1, '').then(() => 'settled (BAD)', failureOf);
  report('17a settling more than the balance is refused', tooMuch === 'exceedsBalance', `balance ${balance}, result ${tooMuch}`);
  const zero = await ctx.admin.rpc('admin_settle', { p_type: 'vendor', p_account: ctx.vendorId, p_amount: 0 });
  report('17b settling zero is refused', /invalid_amount/.test(zero.error?.message ?? ''), `error ${zero.error?.message ?? 'none'}`);
  if (balance > 0) {
    await cash.settle('vendor', ctx.vendorId, balance, 'cycle test');
    const after = (await cash.accounts('vendor')).find((a) => a.accountId === ctx.vendorId)?.balancePiasters;
    report('17c a full settlement brings the vendor balance to zero', after === 0, `before ${balance}, after ${after}`);
  } else {
    later('17c settlement happy path', 'the cycle delivers no order, so the vendor owed balance is zero');
  }

  // 18. the vendor's payouts screen reads the same ledger
  const payouts = await createSupabasePayoutsRepository(ctx.vendor).read(ctx.vendorId, null).then((p) => p, () => null);
  const { totals } = payouts ?? { totals: null };
  report('18a vendor reads its own payouts, and the totals add up',
    !!totals && totals.foodPiasters + totals.adjustmentPiasters - totals.settledPiasters === totals.balancePiasters,
    totals ? `balance ${totals.balancePiasters}` : 'read failed');
  const foreign = await createSupabasePayoutsRepository(ctx.vendor)
    .read('00000000-0000-4000-8000-0000000000ff', null).then(() => 'read (BAD)', failureOf);
  report('18b a vendor cannot read another vendor payouts', foreign === 'notYourVendor', `result ${foreign}`);

  // 19. a customer cannot reach the admin functions
  const denied = await ctx.customer.rpc('admin_settle', { p_type: 'vendor', p_account: ctx.vendorId, p_amount: 1 });
  const deniedList = await ctx.customer.rpc('admin_riders_list');
  report('19 a customer cannot settle or list riders',
    /not_admin/.test(denied.error?.message ?? '') && /not_admin/.test(deniedList.error?.message ?? ''),
    `settle ${denied.error?.message ?? 'allowed (BAD)'}, list ${deniedList.error?.message ?? 'allowed (BAD)'}`);

  // leave nothing active: driver mode off, no vendor link
  if (riderId) {
    await riders.link(riderId, null).catch(() => undefined);
    await riders.decide(riderId, 'revoke').catch(() => undefined);
  }
}
