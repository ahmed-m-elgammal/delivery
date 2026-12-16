// Riders, delivery and cash legs of the dashboards cycle (migrations 0059 and
// 0060), run by dashboards-cycle.mts with the same logins. They use the
// dashboards' own repositories. Once the rider is approved the admin hands it
// the order, the rider walks picked_up, on_the_way and delivered, and the
// database writes the cash ledger from that delivery (0060). The vendor and
// rider balances are then real, and the settlement happy path settles a real
// balance. The refusals are always asserted. The rider it makes is the cycle
// customer's login, switched off and unlinked again at the end, so nothing
// stays active between runs.
//
// The delivery steps go through tools/deliver_dash_cycle.sh: the app has no
// rider screens yet, and clients cannot insert an order event, so that one
// script writes them on the test project with the guards the seed and cleanup
// scripts use.
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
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
  orderId: string;
  partId: string;
  report: (step: string, ok: boolean, observed: string) => void;
  later: (step: string, why: string) => void;
}

const failureOf = (e: unknown) => (e instanceof MoneyError ? e.failure : `raw ${(e as Error).message}`);
const errOf = (e: { code?: string; message?: string } | null) =>
  e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none';
const RIDER_TOOL = fileURLToPath(new URL('../../tools/deliver_dash_cycle.sh', import.meta.url));
const riderTool = (args: string[]): string => {
  try {
    return execFileSync('bash', [RIDER_TOOL, ...args], { encoding: 'utf8', env: process.env });
  } catch (e) {
    const failed = e as { stderr?: string; message: string };
    throw new Error(`${args[0]}: ${(failed.stderr ?? '').trim() || failed.message}`);
  }
};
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

  // 16. admin switches driver mode off and on again. Every decision carries the
  // row's current decision revision, because the server refuses a null or stale
  // one (0184, 0185), and the way back from revoked is Restore: approving a
  // revoked rider is refused by design (admin-riders/domain/riders.ts).
  if (riderId) {
    const before = (await riders.list()).find((r) => r.userId === riderId);
    await riders.decide(riderId, 'revoke', before?.decisionRevision ?? '').catch(() => undefined);
    const off = (await riders.list()).find((r) => r.userId === riderId);
    await riders.decide(riderId, 'restore', off?.decisionRevision ?? '').catch(() => undefined);
    const on = (await riders.list()).find((r) => r.userId === riderId);
    report('16 driver mode can be turned off and restored',
      off?.status === 'revoked' && on?.status === 'approved' && !off.isOnline, `off ${off?.status}, back ${on?.status}`);
  }

  // 16b-16e. the order goes to the rider and comes back delivered: the admin
  // assigns it, the rider walks the delivery steps, and the database writes the
  // cash ledger from the delivered event (0060).
  if (riderId && ctx.orderId && ctx.partId) {
    try {
      // admin_assign_rider only takes a rider with no vendor, so leg 14's link
      // comes off again first
      await riders.link(riderId, null);
      riderTool(['online', riderId]);
      const assigned = await ctx.admin.rpc('admin_assign_rider', {
        p_order_id: ctx.orderId,
        p_rider_id: riderId,
      });
      const held = await ctx.admin.from('order_parts').select('rider_id').eq('id', ctx.partId).maybeSingle();
      const heldBy = (held.data as { rider_id?: string } | null)?.rider_id;
      report('16b the admin hands the order to the approved rider',
        !assigned.error && heldBy === riderId, `rider on the part ${heldBy === riderId}, error ${errOf(assigned.error)}`);

      riderTool(['deliver', ctx.orderId, ctx.partId, riderId]);
      const moved = await ctx.admin.from('order_parts').select('status_code').eq('id', ctx.partId).maybeSingle();
      const movedTo = (moved.data as { status_code?: string } | null)?.status_code;
      report('16c the rider picks the order up and delivers it', movedTo === 'delivered', `part ${movedTo ?? 'none'}`);

      // what the delivery wrote, read back from the ledger against the order's
      // own totals: no rate is hardcoded here
      const orderRow = await ctx.admin
        .from('orders').select('items_total, delivery_fee_total').eq('id', ctx.orderId).maybeSingle();
      const totals = orderRow.data as { items_total: number; delivery_fee_total: number } | null;
      const items = Number(totals?.items_total ?? 0);
      const fee = Number(totals?.delivery_fee_total ?? 0);
      const ledger = await ctx.admin.from('ledger_entries')
        .select('account_type, entry_type, amount, created_by').eq('order_id', ctx.orderId);
      const rows = (ledger.data ?? []) as
        { account_type: string; entry_type: string; amount: number; created_by: string | null }[];
      const sum = (type: string) => rows.filter((r) => r.entry_type === type).reduce((n, r) => n + Number(r.amount), 0);
      const collected = sum('cash_collected');
      const earning = sum('rider_earning');
      const commission = sum('platform_fee');
      if (!rows.length) {
        later('16d the delivery writes the cash ledger',
          'the delivery ledger trigger (0060) is not applied on this project yet');
      } else {
        report('16d the delivery writes the cash ledger from the order totals',
          collected === items + fee && sum('vendor_food_due') === items
            && commission > 0 && commission < fee && earning === commission - fee
            && rows.some((r) => r.entry_type === 'cash_collected' && r.created_by === riderId),
          `${rows.length} rows, cash ${collected}, food ${sum('vendor_food_due')}, commission ${commission}, earning ${earning}`);
      }
      const riderBalance = (await cash.accounts('rider').catch(() => []))
        .find((a) => a.accountId === riderId)?.balancePiasters ?? 0;
      report('16e the rider account holds what the rider collected', riderBalance === collected + earning,
        `balance ${riderBalance}, cash ${collected}, earning ${earning}`);
    } catch (e) {
      report('16b-16e the order goes to the rider and comes back delivered', false, `error ${failureOf(e)}`);
    }
  } else {
    later('16b-16e the delivery and its ledger', 'the cycle has no order part to deliver');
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
    later('17c settlement happy path', 'no ledger balance on the vendor yet (0060 not applied, or no delivery)');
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
    const row = (await riders.list()).find((r) => r.userId === riderId);
    if (row?.status !== 'revoked') {
      await riders.decide(riderId, 'revoke', row?.decisionRevision ?? '').catch(() => undefined);
    }
  }
}
