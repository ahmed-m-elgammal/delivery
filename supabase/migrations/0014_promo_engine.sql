-- 0014: server-side promo validation and discount pricing (task 0.19,
-- rules-v1 section 2). Vendor discount first, then the code on the new total
-- (Q10). A discount never takes a total below zero (Q55).
-- p_items: jsonb array of {"vendor_id": uuid, "line_total": bigint}
create or replace function price_promo(
  p_code text,
  p_user_id uuid,
  p_items jsonb,
  p_delivery_fee bigint,
  p_vendor_discount bigint default 0,
  p_now timestamptz default now()
) returns jsonb
language plpgsql stable as $$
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
      v_disc_products := v_promo.value;
    end if;
    if v_promo.applies_to in ('delivery_fee', 'both') then
      v_disc_delivery := v_promo.value;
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
