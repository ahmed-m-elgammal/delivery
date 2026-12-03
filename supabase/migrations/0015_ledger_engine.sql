-- 0015: cash ledger writes on delivery and refusal (task 0.21,
-- rules-v1 sections 3, 5, 7, 11). Commission, rider earning and ledger
-- entries are written once per order (Q5). Own-rider and pickup parts write
-- nothing [AGREED]. Vendor-linked riders earn nothing from the platform
-- [PROPOSED, still unconfirmed by Ali].

-- fixed account id for the platform account in the ledger [MY PICK, flagged]
create or replace function platform_account_id() returns uuid
language sql immutable as $$
  select '00000000-0000-0000-0000-000000000000'::uuid
$$;

create or replace function record_delivery_ledger(
  p_order_id uuid,
  p_actor uuid default null
) returns void
language plpgsql volatile as $$
declare
  v_order orders%rowtype;
  v_part order_parts%rowtype;
  v_rider uuid;
  v_pct numeric;
  v_commission bigint;
  v_earning bigint;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    raise exception 'record_delivery_ledger: unknown order %', p_order_id;
  end if;
  -- idempotent: delivery entries are written once per order
  if exists (select 1 from ledger_entries
             where order_id = p_order_id and entry_type = 'cash_collected') then
    return;
  end if;

  select * into v_part from order_parts
   where order_id = p_order_id and fulfilment = 'delivery'
     and delivery_mode = 'platform_riders'
   order by created_at limit 1;
  if not found then
    return; -- pickup and own-rider orders write no ledger entries [AGREED]
  end if;

  v_rider := v_part.rider_id;
  v_pct := coalesce(v_part.commission_pct, setting_num('commission_pct'));
  -- commission from the original (full) fee even under a platform promo (Q13)
  v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
  v_earning := v_order.delivery_fee_total - v_commission;

  if v_rider is not null then
    -- the rider owes the cash collected minus their earning (rules-v1 s.11)
    insert into ledger_entries
      (account_type, account_id, order_id, entry_type, amount, created_by)
    values
      ('rider', v_rider, p_order_id, 'cash_collected', v_order.total_payable, p_actor),
      ('rider', v_rider, p_order_id, 'rider_earning', -v_earning, p_actor);
  end if;

  -- each vendor is owed its food total, minus any vendor-funded discount
  for v_part in
    select * from order_parts where order_id = p_order_id
  loop
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('vendor', v_part.vendor_id, p_order_id, v_part.id, 'vendor_food_due',
       v_part.items_total - coalesce(v_part.discount, 0), p_actor);
  end loop;

  insert into ledger_entries
    (account_type, account_id, order_id, entry_type, amount, created_by)
  values
    ('platform', platform_account_id(), p_order_id, 'platform_fee', v_commission, p_actor);
end;
$$;

-- refusal (rules-v1 section 7): the customer owes the delivery fee; for
-- non-returnable (needs-preparation on) items the customer also owes the food
-- and the platform pays the vendor in full. The rider earns as normal (Q25).
create or replace function record_refusal_ledger(
  p_part_id uuid,
  p_actor uuid default null
) returns void
language plpgsql volatile as $$
declare
  v_part order_parts%rowtype;
  v_order orders%rowtype;
  v_food_due bigint;
  v_pct numeric;
  v_earning bigint;
begin
  select * into v_part from order_parts where id = p_part_id;
  if not found then
    raise exception 'record_refusal_ledger: unknown part %', p_part_id;
  end if;
  select * into v_order from orders where id = v_part.order_id;
  if v_part.fulfilment = 'pickup' or v_part.delivery_mode = 'own_riders' then
    return; -- no ledger entries for pickup or own-rider parts [AGREED]
  end if;

  select coalesce(sum(coalesce(i.final_total, i.line_total)), 0) into v_food_due
    from order_items i
   where i.part_id = p_part_id and i.cancelled_at is null
     and coalesce((select needs_preparation from items where id = i.item_id), true);

  insert into ledger_entries
    (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
  values
    ('customer', v_order.customer_id, v_order.id, p_part_id, 'refusal_fee',
     v_order.delivery_fee_total, p_actor);

  if v_food_due > 0 then
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('customer', v_order.customer_id, v_order.id, p_part_id, 'refusal_food_due',
       v_food_due, p_actor),
      ('vendor', v_part.vendor_id, v_order.id, p_part_id, 'vendor_food_due',
       v_food_due, p_actor);
  end if;

  if v_part.rider_id is not null then
    v_pct := coalesce(v_part.commission_pct, setting_num('commission_pct'));
    v_earning := v_order.delivery_fee_total - calc_commission(v_order.delivery_fee_total, v_pct);
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('rider', v_part.rider_id, v_order.id, p_part_id, 'rider_earning', -v_earning, p_actor);
  end if;
end;
$$;
