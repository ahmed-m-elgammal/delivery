-- 0250: a prepaid delivery writes no cash into the rider's hands.
--
-- 0105 is the current record_delivery_ledger. This is that function with the one
-- insert wrapped in the method's own flag (0248):
--
--   cash_collected is written only when the method collects at the door.
--
-- Everything else is unchanged, and that is the point. The vendor's food due, the
-- platform fee, and the rider's earning are written for every delivered part,
-- prepaid or not: the platform owes those whoever paid the customer's bill. What
-- a prepaid order must not do is add money to a rider's cash position, because he
-- never received it and would be asked to settle it.
--
-- The effect on his balance: a cash order of 500 with a 50 fee and a 10
-- commission leaves +460 (he owes it). The same order prepaid leaves -40 (the
-- platform owes him his fee), and admin_payout refuses to run unless the balance
-- is negative, so he is paid rather than charged.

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
    -- the rider only owes cash he actually took. A prepaid order writes no
    -- cash_collected entry at all, so his balance goes negative by his earning
    -- and admin_payout (0103) pays him his fee. Everything else - the vendor's
    -- food due, the commission, his earning - is unchanged, because the platform
    -- still owes those whoever paid the customer's bill.
    if method_collects_at_door(v_order.payment_method) then
      insert into ledger_entries
        (account_type, account_id, order_id, part_id, entry_type, amount, created_by)
      values
        ('rider', v_part.rider_id, p_order_id, v_part.id, 'cash_collected',
         v_cash, p_actor);
    end if;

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
