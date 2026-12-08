-- 0144: a vendor promo cannot discount another vendor's delivery fee.
--
-- 0142 and 0143 keep a vendor code products-only at the two places the product
-- creates one, but a money path should not depend on the product being the only
-- writer. Test files leave active vendor rows behind (supabase/tests/
-- 006_promos.sql, 008_rls_roles.sql and 017_discount_split.sql each insert one),
-- so a row that reaches this table is unguarded by definition. Separately, a
-- delivery-shaped vendor row can only arrive today by hand, since the product
-- refuses to make one.
-- price_promo (0040) scoped the products base by vendor and computed the
-- delivery half straight from p_delivery_fee, so any such row still took the fee
-- off another vendor's cart.
--
-- The rule here is the products half's rule, applied to the fee: a vendor promo
-- discounts delivery only when the whole cart is that vendor's. It answers valid
-- with nothing off, it does not error. Platform promos are unchanged and still
-- apply platform-wide.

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

  -- a vendor promo's delivery half belongs to that vendor's delivery: it only
  -- touches the fee when the whole cart is that vendor's. The products half is
  -- already scoped line by line above, so a vendor code on another vendor's
  -- cart still answers valid with nothing off rather than erroring. A platform
  -- promo stays platform-wide, which is what it is for.
  if v_promo.source = 'vendor' and exists (
    select 1 from jsonb_array_elements(p_items) l
     where (l ->> 'vendor_id')::uuid is distinct from v_promo.vendor_id) then
    v_disc_delivery := 0;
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
