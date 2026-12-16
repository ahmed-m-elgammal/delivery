-- 0213: the money that follows a refusal decision.
--
-- The outcome function that calls this is 0214; the codes, the payer map and
-- the decision row it hangs on are 0212.
--
-- A refusal today is an admin typing a reason (0065) and the rider having no
-- move but "delivered", which writes cash_collected against him for food nobody
-- took (0060, 0024). This is the one door: rider, admin, vendor or system calls
-- order_part_outcome, the part's own state machine decides what is legal from
-- where, the reason's actor list decides who may say it, and the money hook
-- fires from the outcome row exactly once.
--
-- Three mechanisms, each earning its keep.
--
-- 1. The money hook hangs off part_outcomes, not off refusals. 0064's trigger
--    on refusals is dropped below, and it does not come back: it has no state
--    guard at all, so a bare insert into refusals writes the full refusal money
--    against the customer, the vendor and the rider for a part nobody refused.
--    The ledger guard inside record_refusal_ledger catches a delivered part
--    that carries cash_collected or vendor_food_due, and that is most delivered
--    parts - but a part sitting at 'cancelled' or 'rejected' has no ledger rows
--    by construction, so it passes the ledger guard, passes the per-part
--    marker, and is charged the fee, the commission and the food both ways. A
--    part an admin cancelled or a vendor rejected, charged as if the customer
--    had refused it. Nothing calls the trigger that way today, which is why it
--    is latent - but leaving it in place would make it a second door beside
--    this one, and the second door would be the unguarded one.
--
--    Fire-once is then the unique index in 0212 plus ledger_entries.outcome_id,
--    not an inference over which entry types happen to exist. The old inference
--    is worse than it looks: its marker is any of refusal_food_due,
--    rider_earning or platform_fee on the part, and refusal_fee carries no
--    part_id at all (0024:149-153), so half of it is an order-level fact that a
--    per-part check cannot see. An outcome_id on every row the decision writes
--    answers "did this decision already run" directly, per decision, by
--    construction.
--
-- 2. The payer map is an exception layer over the item rule, never a
--    replacement. record_refusal_ledger keeps its 0024 body and gains three
--    optional arguments: the payer of the fee, of non-returnable food and of
--    returnable food, plus the outcome row that owns the entries. Called with
--    none of them it behaves exactly as 0105 does, which is what the ledger
--    tests that call it directly still assert. Called from the outcome path it
--    moves one cost line to another account and nothing else. A mixed cart
--    therefore still splits per item (rules-v1 7.1, Q53).
--
-- 3. Two outcomes in one function. 'refused' walks the state machine and writes
--    the status event. 'theft' writes money and no event at all: a part the
--    rider already swiped delivered cannot move (0026:71-76), and "he marked it
--    delivered and the customer says it never arrived" is exactly the case the
--    state machine cannot express.
--
-- Order of operations inside the function is load-bearing and a test pins it:
-- lock order then part (0106), validate, insert the outcome (money fires here,
-- while the food is still counted from the items standing), insert the refusal
-- row, insert the event, and stamp the items cancelled LAST. 0065:8-12 says the
-- same thing in words: stamp first and the food is free, silently.
--
-- No shift check on purpose: a rider ending at 23:58 and refusing at 23:59 must
-- still be able to record it, and 0188's active_part refusal is about ending a
-- shift, not about telling the truth.
--
-- A held part is refused outright (outcome:part_held), as rider_order_action and
-- vendor_order_action both do (0106). That is not only about money: nothing
-- clears orders' hold flag except the two sync triggers (0025), so a held part
-- that ended terminal would stay flagged held, and the vendor's own policy hides
-- any held part (0025:52-55) - the vendor would never see the refusal or its
-- payout line. Refusing the call is what keeps a terminal part from being left
-- flagged, and it is why this path has nothing to clear.

-- Whether the order's delivery fee has been ledgered, net of any reversal.
-- 0024:23-29 asked only whether a fee row exists, which stops being the same
-- question once an admin override (0216) reverses a decision's money and writes
-- a new set: the reversal leaves the old row in place (the ledger is
-- append-only) and the net is zero again, so the fee must be chargeable again.
-- Unreversed, this answers exactly what it answered before.
create or replace function order_fee_ledgered(p_order_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(sum(amount), 0) <> 0
    from ledger_entries
   where order_id = p_order_id
     and (entry_type = 'refusal_fee'
          or (entry_type = 'platform_fee' and part_id is null))
$$;

-- The two-argument writer from 0015/0105 is dropped, not left beside this one:
-- a six-argument function with every argument defaulted and a two-argument one
-- make a one- or two-argument call "not unique", and every existing caller in
-- the suite is exactly that.
drop function if exists record_refusal_ledger(uuid, uuid);

-- The payer-aware refusal writer. With no payer arguments it is 0105's body
-- unchanged; the fee, its commission and the rider earning are still written
-- once per order, by whichever path ledgers first (Q5, L1, L2).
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
  if v_part.fulfilment = 'pickup' or v_part.delivery_mode = 'own_riders' then
    return; -- no ledger entries for pickup or own-rider parts [AGREED]
  end if;
  if exists (select 1 from ledger_entries
             where part_id = p_part_id
               and entry_type in ('cash_collected', 'vendor_food_due')) then
    raise exception 'record_refusal_ledger: part % is already delivered in the ledger',
      p_part_id;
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
  if not order_fee_ledgered(v_order.id) then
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

comment on function record_refusal_ledger(uuid, uuid, text, text, text, uuid) is
  'The refusal money writer. Payer arguments are the map exceptions: null means the item rule (customer owes the fee, plus non-returnable food, vendor paid in full). p_outcome_id stamps every row it writes, so an override can find and reverse exactly its own money.';

-- The one place a decision turns into money.
create or replace function refusal_write_money(p_outcome_id uuid)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_o part_outcomes%rowtype;
  v_rider uuid;
begin
  select * into v_o from part_outcomes where id = p_outcome_id;
  if not found then
    return;
  end if;

  if v_o.outcome = 'refused' then
    perform record_refusal_ledger(v_o.part_id, v_o.actor_id, v_o.payer_fee,
                                  v_o.payer_food, v_o.payer_returnable, v_o.id);
    return;
  end if;

  -- theft: money only. The rider took the food, so the cash_collected row the
  -- delivery wrote is reversed - he never collected it - and the food is
  -- debited against him. The trip fee stays: he made the trip. Nothing is
  -- written on a status, because the part is already terminal.
  select rider_id into v_rider from order_parts where id = v_o.part_id;
  if v_rider is null then
    raise exception 'refusal_write_money: theft on part % with no rider', v_o.part_id;
  end if;
  insert into ledger_entries
    (account_type, account_id, order_id, part_id, entry_type, amount,
     reverses_entry_id, note, outcome_id, created_by)
  select 'rider', v_rider, le.order_id, le.part_id, le.entry_type, -le.amount,
         le.id, 'theft: the cash was never collected', v_o.id, v_o.actor_id
    from ledger_entries le
   where le.part_id = v_o.part_id
     and le.entry_type = 'cash_collected'
     and le.reverses_entry_id is null;
  insert into ledger_entries
    (account_type, account_id, order_id, part_id, entry_type, amount, note,
     outcome_id, created_by)
  values
    ('rider', v_rider, v_o.order_id, v_o.part_id, 'adjustment',
     v_o.food_piasters + v_o.returnable_piasters,
     'theft: the food the rider took', v_o.id, v_o.actor_id);
end;
$$;

create or replace function part_outcomes_write_money() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform refusal_write_money(new.id);
  return new;
end;
$$;

drop trigger if exists part_outcomes_money on part_outcomes;
create trigger part_outcomes_money
  after insert on part_outcomes
  for each row execute function part_outcomes_write_money();

-- 0064's trigger is retired, not extended: the decision row is now the hook,
-- and two hooks would be two answers to "did the money already run". The
-- function stays for the rows that were written before this migration.
drop trigger if exists refusals_ledger on refusals;
