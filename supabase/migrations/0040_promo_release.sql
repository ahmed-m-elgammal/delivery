-- 0040: a promo redemption is released when its order is cancelled, so the
-- code works again (main's call, 4 Dec 05:16). Released means the row is
-- marked, never deleted: the single-use check ignores released rows and a
-- released use stops counting against total_limit. Once the customer can no
-- longer cancel, their use stays spent.

alter table promo_uses
  add column released_at timestamptz,
  add column release_reason text;

comment on column promo_uses.released_at is
  'When the order was cancelled and the redemption was freed (0040).';

-- the live-use lookups run on every price: keep them small
create index promo_uses_live_idx on promo_uses (promo_id, user_id)
  where released_at is null;

-- idempotent by construction: only unreleased rows are touched, so a double
-- cancel cannot free two uses
create or replace function release_promo_uses(
  p_order_id uuid,
  p_reason text default 'order_cancelled'
) returns int
language plpgsql volatile security definer set search_path = public as $$
declare
  v_count int;
begin
  update promo_uses
     set released_at = now(), release_reason = p_reason
   where order_id = p_order_id and released_at is null;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function release_promo_uses(uuid, text) from public;

-- one place decides a cancellation: the derived status every cancel path
-- already writes (customer before acceptance, vendor, admin)
create or replace function release_promo_on_cancel() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.derived_status = 'cancelled'
     and old.derived_status is distinct from 'cancelled' then
    perform release_promo_uses(new.id);
  end if;
  return new;
end;
$$;

create trigger orders_release_promo_on_cancel
  after update of derived_status on orders
  for each row execute function release_promo_on_cancel();

-- both pricing paths must ignore released rows, or a freed code still reads
-- as already_used at the next price

create or replace function price_promo(
  p_code text,
  p_user_id uuid,
  p_items jsonb,
  p_delivery_fee bigint,
  p_vendor_discount bigint default 0,
  p_now timestamptz default now()
) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_promo promos%rowtype;
  v_items_base bigint;
  v_products_base numeric;
  v_disc_products numeric := 0;
  v_disc_delivery numeric := 0;
  v_uses int;
begin
  select * into v_promo from promos
   where upper(code) = upper(p_code) and status = 'active';
  if not found then
    return jsonb_build_object('valid', false, 'error', 'not_found');
  end if;
  if p_now < v_promo.starts_at or p_now >= v_promo.expires_at then
    return jsonb_build_object('valid', false, 'error', 'not_in_period');
  end if;
  if v_promo.reuse_mode = 'single_use' and exists (
    select 1 from promo_uses
     where promo_id = v_promo.id and user_id = p_user_id
       and released_at is null
  ) then
    return jsonb_build_object('valid', false, 'error', 'already_used');
  end if;
  if v_promo.total_limit is not null then
    select count(*) into v_uses from promo_uses
     where promo_id = v_promo.id and released_at is null;
    if v_uses >= v_promo.total_limit then
      return jsonb_build_object('valid', false, 'error', 'exhausted');
    end if;
  end if;

  -- a vendor promo discounts only that vendor's items (AGREED)
  select coalesce(sum((l ->> 'line_total')::bigint), 0) into v_items_base
    from jsonb_array_elements(p_items) l
   where v_promo.source = 'platform'
      or (l ->> 'vendor_id')::uuid = v_promo.vendor_id;

  -- vendor discount first, then the promo on the new total (Q10)
  v_products_base := greatest(v_items_base - coalesce(p_vendor_discount, 0), 0);

  if v_promo.discount_type = 'percent' then
    if v_promo.applies_to in ('products', 'both') then
      v_disc_products := round(v_products_base * v_promo.value / 100.0);
    end if;
    if v_promo.applies_to in ('delivery_fee', 'both') then
      v_disc_delivery := round(p_delivery_fee * v_promo.value / 100.0);
    end if;
  elsif v_promo.discount_type = 'fixed' then
    if v_promo.applies_to in ('products', 'both') then
      v_disc_products := least(v_promo.value, v_products_base);
    end if;
    if v_promo.applies_to = 'delivery_fee' then
      v_disc_delivery := v_promo.value;
    elsif v_promo.applies_to = 'both' then
      -- fixed both: products first, the remainder to the fee; products plus
      -- delivery discount never exceeds the promo value (review item 10)
      v_disc_delivery := v_promo.value - least(v_promo.value, v_products_base);
    end if;
  elsif v_promo.discount_type = 'free_delivery' then
    v_disc_delivery := p_delivery_fee;
  end if;

  -- optional max discount caps the total discount (Q54): products keep
  -- their rounded value, the fee gets the remainder, so an odd cap is
  -- never exceeded by a piaster (review P1)
  if v_promo.max_discount is not null
     and v_disc_products + v_disc_delivery > v_promo.max_discount then
    v_disc_products := least(v_disc_products, v_promo.max_discount);
    v_disc_delivery := v_promo.max_discount - v_disc_products;
  end if;

  -- never below zero (Q55)
  v_disc_products := least(v_disc_products, v_products_base);
  v_disc_delivery := least(v_disc_delivery, p_delivery_fee);

  return jsonb_build_object(
    'valid', true,
    'promo_id', v_promo.id,
    'discount_products', v_disc_products::bigint,
    'discount_delivery', v_disc_delivery::bigint,
    'discount_total', (v_disc_products + v_disc_delivery)::bigint,
    'funded_by', v_promo.funded_by
  );
end;
$$;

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
