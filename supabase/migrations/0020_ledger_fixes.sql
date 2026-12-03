-- 0020: ledger correctness from the independent review (items 2, 3, 12, 13).
-- record_delivery_ledger now entries only delivered platform-rider parts:
-- pickup and own-rider parts never write entries [AGREED]. Rider cash is per
-- part collected, not orders.total_payable; the whole-order fee (Q5) rides
-- with the first delivered platform part that has a rider [MY PICK, flagged].
-- record_refusal_ledger is idempotent per part, charges the fee once per
-- order (Q5) and writes the platform commission on it. Idempotency markers
-- no longer depend on rider presence: vendor_food_due is unconditional per
-- delivered platform part, refusal_fee once per order, and unique indexes
-- back both at the database level.

create unique index ledger_entries_once_per_part
  on ledger_entries (part_id, entry_type, account_type)
  where part_id is not null
    and entry_type in ('cash_collected', 'rider_earning', 'vendor_food_due',
                       'refusal_food_due', 'platform_fee');

create unique index ledger_entries_fee_once_per_order
  on ledger_entries (order_id)
  where entry_type = 'platform_fee' and part_id is null;

create unique index ledger_entries_refusal_fee_once_per_order
  on ledger_entries (order_id)
  where entry_type = 'refusal_fee';

create or replace function record_delivery_ledger(
  p_order_id uuid,
  p_actor uuid default null
) returns void
language plpgsql volatile as $$
declare
  v_order orders%rowtype;
  v_part order_parts%rowtype;
  v_pct numeric;
  v_commission bigint;
  v_earning bigint;
  v_cash bigint;
  v_fee_written boolean;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    raise exception 'record_delivery_ledger: unknown order %', p_order_id;
  end if;

  -- the whole-order fee is ledgered once, with the first delivered
  -- platform part (Q5); platform_fee with a null part is the marker
  v_fee_written := exists (
    select 1 from ledger_entries
     where order_id = p_order_id and entry_type = 'platform_fee'
       and part_id is null);

  for v_part in
    select p.* from order_parts p
     join status_steps ss
       on ss.flow_code = p.flow_code and ss.code = p.status_code
    where p.order_id = p_order_id
      and p.fulfilment = 'delivery'
      and p.delivery_mode = 'platform_riders'
      and ss.is_terminal and ss.kind = 'normal'
      and not exists (select 1 from ledger_entries le
                      where le.part_id = p.id
                        and le.entry_type = 'vendor_food_due')
    order by p.created_at, p.id
  loop
    -- each vendor is owed its food total, minus any vendor-funded discount
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('vendor', v_part.vendor_id, p_order_id, v_part.id, 'vendor_food_due',
       v_part.items_total - coalesce(v_part.discount, 0), p_actor);

    if v_part.rider_id is not null then
      -- each rider is debited only for the part he collected (item 13)
      v_cash := v_part.items_total - coalesce(v_part.discount, 0);
      if not v_fee_written then
        v_cash := v_cash + v_order.delivery_fee_total;
      end if;
      insert into ledger_entries
        (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
      values
        ('rider', v_part.rider_id, p_order_id, v_part.id, 'cash_collected',
         v_cash, p_actor);
    end if;

    if not v_fee_written then
      -- commission from the original (full) fee even under a platform promo (Q13)
      v_pct := coalesce(v_part.commission_pct, setting_num('commission_pct'));
      v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
      v_earning := v_order.delivery_fee_total - v_commission;
      if v_part.rider_id is not null then
        insert into ledger_entries
          (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
        values
          ('rider', v_part.rider_id, p_order_id, v_part.id, 'rider_earning',
           -v_earning, p_actor);
      end if;
      insert into ledger_entries
        (account_type, account_id, order_id, entry_type, amount, created_by)
      values
        ('platform', platform_account_id(), p_order_id, 'platform_fee',
         v_commission, p_actor);
      v_fee_written := true;
    end if;
  end loop;
end;
$$;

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
  v_commission bigint;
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
  if exists (select 1 from ledger_entries
             where part_id = p_part_id
               and entry_type in ('cash_collected', 'vendor_food_due')) then
    raise exception 'record_refusal_ledger: part % is already delivered in the ledger',
      p_part_id;
  end if;
  -- per-part idempotency: this part's refusal entries are the marker
  if exists (select 1 from ledger_entries
             where part_id = p_part_id
               and entry_type in ('refusal_food_due', 'rider_earning',
                                  'platform_fee')) then
    return;
  end if;

  -- the delivery fee and its commission are charged once per order, even
  -- with several refused parts (Q5); the refusal commission is scoped to
  -- the first refused part so it never collides with a delivery commission
  if not exists (select 1 from ledger_entries
                 where order_id = v_order.id and entry_type = 'refusal_fee') then
    v_pct := coalesce(v_part.commission_pct, setting_num('commission_pct'));
    v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
    insert into ledger_entries
      (account_type, account_id, order_id, entry_type, amount, created_by)
    values
      ('customer', v_order.customer_id, v_order.id, 'refusal_fee',
       v_order.delivery_fee_total, p_actor);
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('platform', platform_account_id(), v_order.id, p_part_id, 'platform_fee',
       v_commission, p_actor);
  end if;

  -- non-returnable (needs-preparation on) food: the customer owes it and
  -- the platform pays the vendor in full (rules-v1 section 7, Q53)
  select coalesce(sum(coalesce(i.final_total, i.line_total)), 0) into v_food_due
    from order_items i
   where i.part_id = p_part_id and i.cancelled_at is null
     and coalesce((select needs_preparation from items where id = i.item_id), true);

  if v_food_due > 0 then
    -- both rows use refusal_food_due: vendor_food_due stays exclusive to
    -- delivery, which keeps the delivered-part guard above unambiguous
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('customer', v_order.customer_id, v_order.id, p_part_id, 'refusal_food_due',
       v_food_due, p_actor),
      ('vendor', v_part.vendor_id, v_order.id, p_part_id, 'refusal_food_due',
       v_food_due, p_actor);
  end if;

  -- the rider earns as normal on a refused order (Q25)
  if v_part.rider_id is not null then
    v_pct := coalesce(v_part.commission_pct, setting_num('commission_pct'));
    v_earning := v_order.delivery_fee_total
               - calc_commission(v_order.delivery_fee_total, v_pct);
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('rider', v_part.rider_id, v_order.id, p_part_id, 'rider_earning',
       -v_earning, p_actor);
  end if;
end;
$$;
