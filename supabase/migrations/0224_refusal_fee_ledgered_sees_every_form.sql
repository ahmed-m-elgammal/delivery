-- 0224: the refusal writer asks "is the order's fee already charged" the way the
-- unique indexes ask it.
--
-- Two defects, one question.
--
-- order_fee_ledgered answers whether the order's fee rows SUM to something other
-- than zero. ledger_entries_refusal_fee_once_per_order (0218) asks whether a
-- forward refusal_fee ROW exists. They part company the moment a correction
-- reverses the fee: the ledger is append-only, so the forward row stays in place
-- with reverses_entry_id null, the sum goes to zero, the guard answers "not
-- charged", the next refused part of that order tries a second forward
-- refusal_fee, and the index refuses it with 23505. The refusal rolls back, so the
-- rider at the door cannot record it at all.
--
-- The sum could not see a fee borne by the rider either: 0213 writes that as an
-- `adjustment` row, which it never counted, so with a payer rule putting the
-- delivery fee on the rider the order's fee stayed chargeable and the next
-- refused part charged the customer a second one - 5000 piasters for a 2500 fee.
--
-- So the refusal writer gets its own question, order_fee_charged, which asks the
-- index's version over every form the fee is written in:
--
--   * a live forward refusal_fee, which is the customer bearing it;
--   * a rider `adjustment` written by a decision whose payer_fee is 'rider',
--     which is the rider bearing it, whether the forward writer posted it or a
--     correction moved it there; and
--   * the order-level platform_fee with no part, which is what
--     record_delivery_ledger writes at delivery (0024:53, 0105:27) and what says
--     the order's fee was charged with the trip.
--
-- order_fee_ledgered itself is left exactly as it is, because it is not only the
-- refusal guard: the rider card's cash to collect (0084:51, 0101:80, 0101:94) and
-- the claim pool (0109:79) read it, and their figures are written against its
-- net-of-rows answer. Moving the refusal path onto its own function is what keeps
-- this fix to the refusal path.
--
-- The consequence, and it is the point: a fee a correction moves off the customer
-- is not charged again by a later refused part of the same order. 0213's comment
-- said the fee "must be chargeable again" after a reversal, and that cannot be
-- honoured against the index - the forward row it would collide with is still
-- there. This is the half that had to move; no index is touched.
--
-- Known corner, left as it is: the rider clause reads a decision's recorded
-- payer_fee, so a second refused part that recorded the fee on the rider but was
-- not the part that charged it can make the guard say "charged" for a later part.
-- That under-collects rather than double-charging, and it needs a third refusal on
-- one order to reach.
--
-- Undo: drop order_fee_charged and re-apply record_refusal_ledger from 0213
-- (create or replace), which restores the order_fee_ledgered call; nothing else in
-- this file persists.

create or replace function order_fee_charged(p_order_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1
                   from ledger_entries le
                  where le.order_id = p_order_id
                    and le.entry_type = 'refusal_fee'
                    and le.reverses_entry_id is null)
      or exists (select 1
                   from ledger_entries le
                  where le.order_id = p_order_id
                    and le.entry_type = 'platform_fee'
                    and le.part_id is null)
      or exists (select 1
                   from ledger_entries le
                   join part_outcomes po on po.id = le.outcome_id
                  where le.order_id = p_order_id
                    and le.entry_type = 'adjustment'
                    and le.account_type = 'rider'
                    and po.payer_fee = 'rider')
$$;

comment on function order_fee_charged(uuid) is
  'Whether the order''s delivery fee is already charged, asked the way the unique indexes ask it: a live forward refusal_fee (the customer bears it), the order-level platform_fee a delivery writes, or a rider adjustment written by a decision that put the fee on the rider. Not a sum, so a correction that reverses the fee cannot make a later refusal collide with ledger_entries_refusal_fee_once_per_order (0224).';

-- The writer, 0213's body with the one guard changed.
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


-- The ACL from 0223 survives a replace; restated so this file stands alone.
revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
  from public;
revoke execute on function order_fee_charged(uuid) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
      from authenticated;
    revoke execute on function order_fee_charged(uuid) from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
      from anon;
    revoke execute on function order_fee_charged(uuid) from anon;
  end if;
end $$;
