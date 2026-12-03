-- 0028: split order_parts.discount into vendor_discount and promo_discount,
-- and set an order's promo discounts server-side (review round 5 on PR #6).
-- order_parts.discount was overloaded: vendor_food_due treated it as
-- vendor-funded while cash_collected treated it as what the customer pays,
-- so a platform product promo either left the rider's cash too high or
-- underpaid the vendor. Now:
--   vendor_discount: vendor-funded product discount on the part
--   promo_discount:  platform-funded product promo on the part
--   vendor_food_due = items_total - vendor_discount
--   cash_collected  = items_total - vendor_discount - promo_discount
--   promo_cost      = sum(promo_discount) + delivery_discount, platform
--                     funded promos only
-- apply_promo_to_order prices a placed order with price_promo, writes
-- promo_id, discount_total, delivery_discount and the per-part split, and
-- consumes the redemption under the promo row lock, all in one
-- transaction. It is service-role only. orders.delivery_discount always
-- comes from the server's own pricing.
-- [builder proposal, covered by Ali's delegation 51996583]

alter table order_parts rename column discount to vendor_discount;
alter table order_parts add constraint order_parts_vendor_discount_check
  check (vendor_discount >= 0);
alter table order_parts add column promo_discount bigint not null default 0
  check (promo_discount >= 0);

-- price a placed order with a promo code and write the discounts
create or replace function apply_promo_to_order(
  p_order_id uuid,
  p_code text,
  p_now timestamptz default now()
) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare
  v_order orders%rowtype;
  v_promo promos%rowtype;
  v_items jsonb;
  v_vendor_disc bigint;
  v_price jsonb;
  v_products bigint;
  v_count int;
  v_base numeric;
  v_i int := 0;
  v_assigned bigint := 0;
  v_share bigint;
  v_part record;
begin
  select * into v_order from orders where id = p_order_id for update;
  if not found then
    raise exception 'apply_promo_to_order: unknown order %', p_order_id;
  end if;
  if v_order.promo_id is not null then
    return jsonb_build_object('valid', false, 'error', 'already_applied');
  end if;
  if exists (select 1 from ledger_entries where order_id = p_order_id) then
    raise exception
      'apply_promo_to_order: order % is already ledgered', p_order_id;
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'vendor_id', p.vendor_id, 'line_total', p.items_total)), '[]'::jsonb),
         coalesce(sum(p.vendor_discount), 0)
    into v_items, v_vendor_disc
    from order_parts p
   where p.order_id = p_order_id;

  v_price := price_promo(p_code, v_order.customer_id, v_items,
                         v_order.delivery_fee_total, v_vendor_disc, p_now);
  if not (v_price ->> 'valid')::boolean then
    return v_price;
  end if;

  -- lock the promo row so redemption is consumed atomically with pricing:
  -- concurrent applications serialize here and single_use / total_limit
  -- hold under races (same discipline as redeem_promo; checkout calls
  -- apply_promo_to_order alone)
  select * into v_promo from promos
   where id = (v_price ->> 'promo_id')::uuid for update;
  if v_promo.reuse_mode = 'single_use' and exists (
    select 1 from promo_uses
     where promo_id = v_promo.id and user_id = v_order.customer_id
  ) then
    return jsonb_build_object('valid', false, 'error', 'already_used');
  end if;
  if v_promo.total_limit is not null
     and (select count(*) from promo_uses where promo_id = v_promo.id)
         >= v_promo.total_limit then
    return jsonb_build_object('valid', false, 'error', 'exhausted');
  end if;
  v_products := (v_price ->> 'discount_products')::bigint;

  -- spread the product discount over the eligible parts pro rata on each
  -- part's base after its vendor discount; the last part takes the
  -- remainder so rounding never loses or gains a piaster
  if v_products > 0 then
    select count(*), coalesce(sum(greatest(p.items_total - p.vendor_discount, 0)), 0)
      into v_count, v_base
      from order_parts p
     where p.order_id = p_order_id
       and (v_promo.source = 'platform' or p.vendor_id = v_promo.vendor_id);

    if v_base > 0 then
      for v_part in
        select p.id, greatest(p.items_total - p.vendor_discount, 0) as base
          from order_parts p
         where p.order_id = p_order_id
           and (v_promo.source = 'platform' or p.vendor_id = v_promo.vendor_id)
         order by p.created_at, p.id
      loop
        v_i := v_i + 1;
        if v_i = v_count then
          v_share := v_products - v_assigned;
        else
          v_share := round_half_up(v_products * v_part.base / v_base);
          v_assigned := v_assigned + v_share;
        end if;
        if v_promo.funded_by = 'platform' then
          update order_parts set promo_discount = promo_discount + v_share
           where id = v_part.id;
        else
          update order_parts set vendor_discount = vendor_discount + v_share
           where id = v_part.id;
        end if;
      end loop;
    end if;
  end if;

  update orders set
    promo_id = v_promo.id,
    discount_total = (v_price ->> 'discount_total')::bigint,
    delivery_discount = (v_price ->> 'discount_delivery')::bigint,
    total_payable = greatest(
      items_total + delivery_fee_total
        - (v_price ->> 'discount_total')::bigint
        - v_vendor_disc, 0)
   where id = p_order_id;
  -- v_vendor_disc is the pre-promo vendor discount sum: a vendor-funded
  -- promo's share is already inside discount_total, so subtracting the
  -- post-update parts would take it twice (review round 5, B1)

  insert into promo_uses (promo_id, user_id, order_id, amount)
  values (v_promo.id, v_order.customer_id, p_order_id,
          (v_price ->> 'discount_total')::bigint);

  return v_price;
end;
$$;

-- server-only, like price_promo and redeem_promo (review round 5, B2):
-- any signed-in user could otherwise reprice another customer's order
revoke all on function apply_promo_to_order(uuid, text, timestamptz) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function apply_promo_to_order(uuid, text, timestamptz) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function apply_promo_to_order(uuid, text, timestamptz) from authenticated;
  end if;
end $$;

-- ledger: vendor_food_due uses vendor_discount only; cash uses both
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
      v_pct := coalesce(v_part.commission_pct, setting_num('commission_pct'));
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
