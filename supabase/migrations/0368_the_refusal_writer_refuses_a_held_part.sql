-- 0368: the refusal money writer refuses a held part, and its pickup arm runs.
--
-- Two notes a reviewer left on 0227, closed in one small file.
--
-- 1. The hold. 0214 refuses a held part with outcome:part_held before it writes
--    a decision, and 0213 says why: nothing clears orders' hold flag except
--    0025's two sync triggers, so a held part that ended terminal stays flagged
--    held and the vendor's own policy hides it - the vendor never sees the
--    refusal or its payout line. The money writer made no such check, so a
--    direct caller could ledger the fee, its commission, the food both ways and
--    the trip for a part whose hold was never cleared. It now makes 0214's check,
--    first, before it writes anything, with 0214's own code.
--
-- 2. The pickup arm. 0227's state check reads
--      case when fulfilment = 'pickup' then status = 'ready_for_pickup' ...
--    but the pickup early return above it fired first, so that arm could never
--    run and 227's "a pickup part at the counter returns quietly" passed
--    whether the arm existed or not. The arm is kept, because a pickup refusal
--    is a real path (0214 allows it at ready_for_pickup) and deleting a real
--    path to make a test pass is the wrong trade. The agreed no-money rule for
--    pickup still returns, but now below the state check, so a pickup part that
--    has not reached the counter raises outcome:wrong_step and a pickup part at
--    the counter returns quietly with nothing written. Own-rider parts keep
--    their 0213 return exactly where it was: this file narrows nothing for them.
--
-- The body is 0227's with those two changes; nothing else moves.
--
-- Undo: re-apply 0227's definition (create or replace), which drops both
-- changes; nothing else in this file persists.

create or replace function record_refusal_ledger(
  p_part_id uuid,
  p_actor uuid default null,
  p_payer_fee text default null,
  p_payer_food text default null,
  p_payer_returnable text default null,
  p_outcome_id uuid default null
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_part order_parts%rowtype;
  v_order orders%rowtype;
  v_food_due bigint;
  v_returnable bigint;
  -- what each account bears across BOTH food classes, before anything is written
  v_vendor_food bigint := 0;
  v_customer_food bigint := 0;
  v_platform_food bigint := 0;
  v_rider_food bigint := 0;
  v_pct numeric;
  v_commission bigint;
  v_earning bigint;
  v_fee_payer text := coalesce(p_payer_fee, 'customer');
  v_food_payer text := coalesce(p_payer_food, 'customer');
begin
  select * into v_part from order_parts where id = p_part_id;
  if not found then
    raise exception 'record_refusal_ledger: unknown part %', p_part_id;
  end if;
  select * into v_order from orders where id = v_part.order_id;

  -- The hold, first, before anything is written: 0214's check and 0214's code.
  -- Nothing clears a part's hold except 0025's two sync triggers, so money
  -- written for a held part would belong to a part that stays flagged held and
  -- that the vendor's own policy hides from the vendor.
  if v_part.is_held then
    raise exception using errcode = 'P0001', message = 'outcome:part_held';
  end if;

  if v_part.delivery_mode = 'own_riders' then
    return; -- no ledger entries for own-rider parts [AGREED]
  end if;
  if exists (select 1 from ledger_entries
             where part_id = p_part_id
               and entry_type in ('cash_collected', 'vendor_food_due')) then
    raise exception 'record_refusal_ledger: part % is already delivered in the ledger',
      p_part_id;
  end if;

  -- Where the part has to be for a refusal to be a fact, the same check 0214
  -- makes before it writes a decision: the rider is at the door with the food
  -- (picked_up or on_the_way), or the customer refused it at the counter
  -- (ready_for_pickup). Without it this is a money writer that trusts its
  -- caller, and on a part still at 'placed' with no rider it writes the fee, its
  -- commission and the food both ways for a bag that never left the shop: 10500
  -- owed by the customer and 8000 credited to the vendor, with the vendor still
  -- holding the food. The message is 0214's own, so a screen that already
  -- handles outcome:wrong_step needs nothing new. The pickup arm below runs:
  -- the pickup return that used to sit above this check is now below it.
  if not (case when v_part.fulfilment = 'pickup'
               then v_part.status_code = 'ready_for_pickup'
               else v_part.status_code in ('picked_up', 'on_the_way') end) then
    raise exception using errcode = 'P0001', message = 'outcome:wrong_step';
  end if;
  -- and only then the agreed no-money rule for a pickup: it sits below the
  -- state check so the pickup arm above can actually run, instead of being
  -- shadowed by this return the way 0227 left it.
  if v_part.fulfilment = 'pickup' then
    return; -- no ledger entries for pickup parts [AGREED]
  end if;

  -- Idempotency, net of reversals. An admin correction (0216) reverses this
  -- decision's rows and rewrites them under the same outcome_id, so the marker
  -- has to ask whether the money still stands rather than whether a row was
  -- ever written - otherwise the correction would reverse the old set and then
  -- decline to write the new one. Unreversed, this answers what 0105 answered.
  if exists (select 1 from ledger_entries
             where part_id = p_part_id
               and (p_outcome_id is null or outcome_id = p_outcome_id)
               and entry_type in ('refusal_food_due', 'rider_earning',
                                  'platform_fee', 'refusal_fee')
             having coalesce(sum(amount), 0) <> 0) then
    return;
  end if;

  -- the delivery fee, and the commission that rides with it. The fee is charged
  -- once per order by whichever path ledgers first (Q5, L1).
  if not order_fee_charged(v_order.id) then
    if v_fee_payer = 'customer' then
      insert into ledger_entries
        (account_type, account_id, order_id, entry_type, amount, outcome_id, created_by)
      values
        ('customer', v_order.customer_id, v_order.id, 'refusal_fee',
         v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0),
         p_outcome_id, p_actor);
      -- Only the global settings rate splits delivery, never a vendor rate.
      v_pct := coalesce((v_order.settings_snapshot ->> 'commission_pct')::numeric,
                        setting_num('commission_pct'));
      v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
      insert into ledger_entries
        (account_type, account_id, order_id, part_id, entry_type, amount, outcome_id, created_by)
      values
        ('platform', platform_account_id(), v_order.id, p_part_id, 'platform_fee',
         v_commission, p_outcome_id, p_actor);
    elsif v_fee_payer = 'rider' and v_part.rider_id is not null then
      insert into ledger_entries
        (account_type, account_id, order_id, part_id, entry_type, amount, note,
         outcome_id, created_by)
      values
        ('rider', v_part.rider_id, v_order.id, p_part_id, 'adjustment',
         v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0),
         'refusal fee borne by the rider', p_outcome_id, p_actor);
    end if;
    -- platform and vendor bear the fee by writing nothing: nobody is charged
    -- for it, and order_fee_ledgered stays false so a delivered part of the
    -- same order still charges it once.
  end if;

  -- the rider earns the trip unless the map names him the payer of the food
  -- (theft): once per order, whoever writes it first (Q25, L2)
  if v_part.rider_id is not null
     and v_food_payer <> 'rider'
     and coalesce((select sum(amount) from ledger_entries
                    where order_id = v_order.id
                      and entry_type = 'rider_earning'), 0) = 0 then
    v_pct := coalesce((v_order.settings_snapshot ->> 'commission_pct')::numeric,
                      setting_num('commission_pct'));
    v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
    v_earning := v_order.delivery_fee_total - v_commission;
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, outcome_id, created_by)
    values
      ('rider', v_part.rider_id, v_order.id, p_part_id, 'rider_earning',
       -v_earning, p_outcome_id, p_actor);
  end if;

  -- The food, both classes, one row per account.
  --
  -- A part can carry a non-returnable line and a returnable one at once (a
  -- grocery order with bread and a hot dish, rules-v1 7.1). Writing the vendor's
  -- refusal_food_due once per class would be the same (part, entry type, account)
  -- twice, and 0218's ledger_entries_once_per_part is unique on exactly that
  -- triple: the second insert raises 23505 and the refusal rolls back. So the
  -- amounts are summed per account first and written once - the shape 0216
  -- already uses - which keeps the guard intact for a genuine double charge.
  --
  -- Sign: the customer's positive is a debt, because that is what place_order
  -- reads. The platform's own cost is NEGATIVE, as a platform-funded promo's cost
  -- is: a positive there would say the platform earned what it just spent. The
  -- rider's positive is what the rider owes, as the fee branch above writes it.
  v_food_due := refusal_food_piasters(p_part_id, true);
  v_returnable := refusal_food_piasters(p_part_id, false);

  if v_food_due > 0 then
    if v_food_payer in ('customer', 'platform', 'rider') then
      v_vendor_food := v_vendor_food + v_food_due;
    end if;
    if v_food_payer = 'customer' then
      v_customer_food := v_customer_food + v_food_due;
    elsif v_food_payer = 'platform' then
      v_platform_food := v_platform_food + v_food_due;
    elsif v_food_payer = 'rider' and v_part.rider_id is not null then
      v_rider_food := v_rider_food + v_food_due;
    end if;
  end if;

  -- returnable food: nothing is owed by default, because the vendor keeps its
  -- goods. A rule that names a payer moves it.
  if v_returnable > 0 and coalesce(p_payer_returnable, 'none') <> 'none' then
    if p_payer_returnable in ('customer', 'platform', 'rider') then
      v_vendor_food := v_vendor_food + v_returnable;
    end if;
    if p_payer_returnable = 'customer' then
      v_customer_food := v_customer_food + v_returnable;
    elsif p_payer_returnable = 'platform' then
      v_platform_food := v_platform_food + v_returnable;
    elsif p_payer_returnable = 'rider' and v_part.rider_id is not null then
      v_rider_food := v_rider_food + v_returnable;
    end if;
  end if;

  -- the vendor is paid in full for whatever the customer, the platform or the
  -- rider bears; refusal_food_due stays exclusive to refusals, so the
  -- delivered-part guard above stays unambiguous
  if v_vendor_food > 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, outcome_id, created_by)
    values
      ('vendor', v_part.vendor_id, v_order.id, p_part_id, 'refusal_food_due',
       v_vendor_food, p_outcome_id, p_actor);
  end if;
  if v_customer_food > 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, outcome_id, created_by)
    values
      ('customer', v_order.customer_id, v_order.id, p_part_id, 'refusal_food_due',
       v_customer_food, p_outcome_id, p_actor);
  end if;
  if v_platform_food > 0 then
    -- the platform bears it, and the vendor is paid above, so the cost needs a
    -- row of its own: a payable with no payer is the thing a ledger exists to
    -- prevent. Negative, so the books balance rather than showing the platform
    -- earning what it spent. admin_revenue (0068) does not count this row;
    -- whether a platform-borne refusal cost belongs on the revenue screen is a
    -- separate decision, not this branch's.
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, outcome_id, created_by)
    values
      ('platform', platform_account_id(), v_order.id, p_part_id, 'refusal_food_due',
       -v_platform_food, p_outcome_id, p_actor);
  end if;
  if v_rider_food > 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, note,
       outcome_id, created_by)
    values
      ('rider', v_part.rider_id, v_order.id, p_part_id, 'adjustment',
       v_rider_food, 'refused food borne by the rider', p_outcome_id, p_actor);
  end if;
end;
$$;



-- The ACL from 0223 and 0226 survives a replace; restated so this file stands alone.
revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
  from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
      from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
      from anon;
  end if;
end $$;
