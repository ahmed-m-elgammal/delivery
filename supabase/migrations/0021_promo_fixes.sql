-- 0021: promo engine hardening (review items 5, 10, 14).
-- price_promo is security definer so total_limit counts see all promo_uses
-- regardless of the caller's RLS view. Fixed promos with applies_to 'both'
-- cap products + delivery discount at the promo value [SPEC PICK, delegated
-- by Ali, review item 10]. Redemption moves to redeem_promo, which locks the
-- promo row so single_use and total_limit are enforced atomically, never
-- check-then-insert. Engine functions are server-only (item 14); client
-- previews will come from a quoting RPC (same pattern as calc_delivery_fee).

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
    return jsonb_build_object('valid', false, 'error', 'not_in_period', 'promo_id', v_promo.id);
  end if;
  if v_promo.reuse_mode = 'single_use' and exists (
    select 1 from promo_uses where promo_id = v_promo.id and user_id = p_user_id
  ) then
    return jsonb_build_object('valid', false, 'error', 'already_used', 'promo_id', v_promo.id);
  end if;
  if v_promo.total_limit is not null then
    select count(*) into v_uses from promo_uses where promo_id = v_promo.id;
    if v_uses >= v_promo.total_limit then
      return jsonb_build_object('valid', false, 'error', 'exhausted', 'promo_id', v_promo.id);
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

  -- optional max discount caps the total discount (Q54)
  if v_promo.max_discount is not null
     and v_disc_products + v_disc_delivery > v_promo.max_discount then
    declare
      v_scale numeric := v_promo.max_discount::numeric
                         / (v_disc_products + v_disc_delivery);
    begin
      v_disc_products := round(v_disc_products * v_scale);
      v_disc_delivery := round(v_disc_delivery * v_scale);
    end;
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

-- atomic redemption at order placement: the promos row lock serializes
-- concurrent redemptions, so single_use and total_limit hold under races
create or replace function redeem_promo(
  p_promo_id uuid,
  p_user_id uuid,
  p_order_id uuid,
  p_amount bigint
) returns void
language plpgsql volatile security definer set search_path = public as $$
declare
  v_promo promos%rowtype;
  v_uses int;
begin
  select * into v_promo from promos where id = p_promo_id for update;
  if not found then
    raise exception 'redeem_promo: unknown promo %', p_promo_id;
  end if;
  if v_promo.status <> 'active'
     or now() < v_promo.starts_at or now() >= v_promo.expires_at then
    raise exception 'redeem_promo: promo % is not usable', p_promo_id;
  end if;
  if v_promo.reuse_mode = 'single_use' and exists (
    select 1 from promo_uses where promo_id = p_promo_id and user_id = p_user_id
  ) then
    raise exception 'redeem_promo: promo % already used by this customer', p_promo_id;
  end if;
  if v_promo.total_limit is not null then
    select count(*) into v_uses from promo_uses where promo_id = p_promo_id;
    if v_uses >= v_promo.total_limit then
      raise exception 'redeem_promo: promo % is exhausted', p_promo_id;
    end if;
  end if;
  insert into promo_uses (promo_id, user_id, order_id, amount)
  values (p_promo_id, p_user_id, p_order_id, p_amount);
end;
$$;

-- engine functions are server-only (review item 14)
revoke execute on function price_promo(text, uuid, jsonb, bigint, bigint, timestamptz) from public;
revoke execute on function redeem_promo(uuid, uuid, uuid, bigint) from public;
revoke execute on function record_delivery_ledger(uuid, uuid) from public;
revoke execute on function record_refusal_ledger(uuid, uuid) from public;
revoke execute on function calc_commission(bigint, numeric) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function price_promo(text, uuid, jsonb, bigint, bigint, timestamptz) from anon;
    revoke execute on function redeem_promo(uuid, uuid, uuid, bigint) from anon;
    revoke execute on function record_delivery_ledger(uuid, uuid) from anon;
    revoke execute on function record_refusal_ledger(uuid, uuid) from anon;
    revoke execute on function calc_commission(bigint, numeric) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function price_promo(text, uuid, jsonb, bigint, bigint, timestamptz) from authenticated;
    revoke execute on function redeem_promo(uuid, uuid, uuid, bigint) from authenticated;
    revoke execute on function record_delivery_ledger(uuid, uuid) from authenticated;
    revoke execute on function record_refusal_ledger(uuid, uuid) from authenticated;
    revoke execute on function calc_commission(bigint, numeric) from authenticated;
  end if;
end $$;
