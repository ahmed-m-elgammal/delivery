-- 0105: the delivery split belongs to settings, not to a vendor deal.
-- Both successful delivery and refusal use the order's global settings
-- snapshot, falling back to current settings only for unsnapshotted orders.
-- Vendor/part override storage and historical append-only entries stay as-is.
-- No food commission: vendors still receive food minus vendor discounts.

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
  v_promo_cost bigint;
  v_fee_written boolean;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    raise exception 'record_delivery_ledger: unknown order %', p_order_id;
  end if;

  v_fee_written := order_fee_ledgered(p_order_id);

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
    if v_part.rider_id is null then
      raise exception
        'record_delivery_ledger: delivered platform part % has no rider', v_part.id;
    end if;

    -- each vendor is owed its food total minus what it funded itself
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('vendor', v_part.vendor_id, p_order_id, v_part.id, 'vendor_food_due',
       v_part.items_total - coalesce(v_part.vendor_discount, 0), p_actor);

    -- the rider owes what the customer actually pays for this part (L3)
    v_cash := v_part.items_total
              - coalesce(v_part.vendor_discount, 0)
              - coalesce(v_part.promo_discount, 0);
    if not v_fee_written then
      v_cash := v_cash + v_order.delivery_fee_total
                       - coalesce(v_order.delivery_discount, 0);
    end if;
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('rider', v_part.rider_id, p_order_id, v_part.id, 'cash_collected',
       v_cash, p_actor);

    if not v_fee_written then
      -- commission and earning from the original fee even under a platform
      -- promo (Q13, Q11)
      -- Only the global settings rate splits delivery, never a vendor rate.
      v_pct := coalesce((v_order.settings_snapshot ->> 'commission_pct')::numeric,
                        setting_num('commission_pct'));
      v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
      v_earning := v_order.delivery_fee_total - v_commission;
      insert into ledger_entries
        (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
      values
        ('rider', v_part.rider_id, p_order_id, v_part.id, 'rider_earning',
         -v_earning, p_actor);
      insert into ledger_entries
        (account_type, account_id, order_id, entry_type, amount, created_by)
      values
        ('platform', platform_account_id(), p_order_id, 'platform_fee',
         v_commission, p_actor);
      -- a platform-funded promo is a platform cost so the books balance
      if v_order.promo_id is not null
         and (select funded_by from promos where id = v_order.promo_id) = 'platform' then
        select coalesce(sum(p.promo_discount), 0)
                 + coalesce(v_order.delivery_discount, 0)
          into v_promo_cost
          from order_parts p where p.order_id = p_order_id;
        if v_promo_cost > 0 then
          insert into ledger_entries
            (account_type, account_id, order_id, entry_type, amount, note, created_by)
          values
            ('platform', platform_account_id(), p_order_id, 'promo_cost',
             -v_promo_cost, 'platform-funded promo discount', p_actor);
        end if;
      end if;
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

  -- the fee, its commission and the rider earning are charged once per
  -- order, by whichever path ledgers first (Q5, L1, L2)
  if not order_fee_ledgered(v_order.id) then
    -- Only the global settings rate splits delivery, never a vendor rate.
    v_pct := coalesce((v_order.settings_snapshot ->> 'commission_pct')::numeric,
                      setting_num('commission_pct'));
    v_commission := calc_commission(v_order.delivery_fee_total, v_pct);
    insert into ledger_entries
      (account_type, account_id, order_id, entry_type, amount, created_by)
    values
      ('customer', v_order.customer_id, v_order.id, 'refusal_fee',
       v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0), p_actor);
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
    values
      ('platform', platform_account_id(), v_order.id, p_part_id, 'platform_fee',
       v_commission, p_actor);
    if v_part.rider_id is not null then
      v_earning := v_order.delivery_fee_total - v_commission;
      insert into ledger_entries
        (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
      values
        ('rider', v_part.rider_id, v_order.id, p_part_id, 'rider_earning',
         -v_earning, p_actor);
    end if;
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
end;
$$;
