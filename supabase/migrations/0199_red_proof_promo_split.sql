-- RED PROOF ONLY, temporary, variant A: apply_promo_to_order redefined so a
-- platform-funded promo lands in vendor_discount instead of promo_discount.
-- It exists to show supabase/tests/017_discount_split.sql fails when the split
-- is wrong. A new migration number is needed because the applier refuses to
-- re-apply an edited recorded file. Not for merging.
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
  -- re-check status and window under the lock: an admin may have pulled
  -- or ended the promo between pricing and redemption (reviewer follow-up
  -- on merged main)
  if v_promo.status <> 'active' then
    return jsonb_build_object('valid', false, 'error', 'not_found');
  end if;
  if p_now < v_promo.starts_at or p_now >= v_promo.expires_at then
    return jsonb_build_object('valid', false, 'error', 'not_in_period');
  end if;
  if v_promo.reuse_mode = 'single_use' and exists (
    select 1 from promo_uses
     where promo_id = v_promo.id and user_id = v_order.customer_id
       and released_at is null
  ) then
    return jsonb_build_object('valid', false, 'error', 'already_used');
  end if;
  if v_promo.total_limit is not null
     and (select count(*) from promo_uses
        where promo_id = v_promo.id and released_at is null)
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
        -- RED PROOF ONLY (variant A): a platform-funded promo is written into
        -- the vendor-funded column, so the platform's share shortens the vendor
        if v_promo.funded_by = 'platform' then
          update order_parts set vendor_discount = vendor_discount + v_share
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
