-- 0044: the cart needs the backend's own number for a promo code before the
-- order exists. price_promo is server-only (0033 revokes it from
-- authenticated), and apply_promo_to_order needs an order id, so neither can
-- price a code the customer is still typing.
--
-- price_cart_promo is the customer-facing wrapper: it prices the code for the
-- signed-in customer and nothing else. Same engine, same answers, so the cart
-- and place_order cannot disagree about what a code is worth.

create or replace function price_cart_promo(
  p_code text,
  p_items jsonb,
  p_delivery_fee bigint,
  p_vendor_discount bigint default 0
) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    -- a guest cannot order (rules-v1), so there is no one to price for
    return jsonb_build_object('valid', false, 'error', 'not_signed_in');
  end if;
  return price_promo(p_code, v_user, p_items, p_delivery_fee,
                     p_vendor_discount, now());
end;
$$;

revoke all on function price_cart_promo(text, jsonb, bigint, bigint)
  from public;
grant execute on function price_cart_promo(text, jsonb, bigint, bigint)
  to authenticated;
