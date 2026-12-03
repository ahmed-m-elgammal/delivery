-- 0027: medium/low review items 17, 18, 19, 23.

-- 17: users can mark a notification read, nothing else. The update grant
-- is column-scoped to the existing read_at.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke update on notifications from authenticated;
    grant update (read_at) on notifications to authenticated;
  end if;
end $$;

-- 18: uniform promo errors to clients: every failure is 'invalid', so the
-- response does not probe which state a code is in. Detail stays
-- server-side in redeem_promo's exceptions.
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
  v_invalid jsonb := jsonb_build_object('valid', false, 'error', 'invalid');
begin
  select * into v_promo from promos
   where upper(code) = upper(p_code) and status = 'active';
  if not found then
    return v_invalid;
  end if;
  if p_now < v_promo.starts_at or p_now >= v_promo.expires_at then
    return v_invalid || jsonb_build_object('promo_id', v_promo.id);
  end if;
  if v_promo.reuse_mode = 'single_use' and exists (
    select 1 from promo_uses where promo_id = v_promo.id and user_id = p_user_id
  ) then
    return v_invalid || jsonb_build_object('promo_id', v_promo.id);
  end if;
  if v_promo.total_limit is not null then
    select count(*) into v_uses from promo_uses where promo_id = v_promo.id;
    if v_uses >= v_promo.total_limit then
      return v_invalid || jsonb_build_object('promo_id', v_promo.id);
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

-- 19: device tokens move to the latest registrant instead of erroring, so a
-- reinstalled app or a new login is never locked out by an old row. The
-- unique constraint stays; registration goes through this function.
create or replace function register_device_token(
  p_fcm_token text,
  p_platform text
) returns uuid
language plpgsql volatile security definer set search_path = public as $$
declare
  v_id uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'register_device_token: not signed in';
  end if;
  insert into device_tokens (user_id, fcm_token, platform)
  values ((select auth.uid()), p_fcm_token, p_platform)
  on conflict (fcm_token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        last_seen_at = now()
  returning id into v_id;
  return v_id;
end;
$$;
revoke execute on function register_device_token(text, text) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function register_device_token(text, text) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function register_device_token(text, text) to authenticated;
  end if;
end $$;

-- 23: one cart, one delivery mode: platform riders and vendor riders never
-- mix in the same order
create or replace function guard_single_delivery_mode() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.fulfilment = 'delivery' and exists (
    select 1 from order_parts p
     where p.order_id = new.order_id and p.fulfilment = 'delivery'
       and p.delivery_mode <> new.delivery_mode
  ) then
    raise exception 'one order cannot mix platform and vendor riders';
  end if;
  return new;
end;
$$;
create trigger order_parts_single_delivery_mode
  before insert on order_parts
  for each row execute function guard_single_delivery_mode();
