-- 0044: a signed-in customer can price a code for the cart, and cannot reach
-- the server-only engine directly. Rolls back.
-- the single-session runner can hand this file the role the previous test
-- left set; this test needs the owner for its fixtures.
reset role;
begin;
insert into auth.users (id) values ('fc000000-0000-4000-8000-000000000001');
insert into users (id, auth_provider) values ('fc000000-0000-4000-8000-000000000001', 'google');
insert into promos (code, source, applies_to, discount_type, value, max_discount,
                    starts_at, expires_at, status, funded_by, reuse_mode) values
 ('CART10', 'platform', 'products', 'percent', 10, null,
  now() - interval '1 day', now() + interval '1 day', 'active', 'platform', 'single_use');

drop table if exists cart_promo_items; -- single-session runner: a re-run must not clash
create temp table cart_promo_items(j jsonb);
insert into cart_promo_items values
  ('[{"vendor_id": "fc000000-0000-4000-8000-0000000000aa", "line_total": 20000}]');

-- the customer-facing wrapper is granted, the engine behind it is not
select t_assert(has_function_privilege('authenticated',
  'price_cart_promo(text, jsonb, bigint, bigint)', 'execute'),
  'authenticated may price a code for the cart');
select t_assert(not has_function_privilege('authenticated',
  'price_promo(text, uuid, jsonb, bigint, bigint, timestamptz)', 'execute'),
  'authenticated still cannot reach the server-only engine');

-- signed in: the backend's own numbers come back
select set_config('request.jwt.claims',
  '{"sub": "fc000000-0000-4000-8000-000000000001"}', false);
select t_assert((price_cart_promo('cart10', (select j from cart_promo_items), 2500)
                 ->> 'valid')::boolean,
  'a signed-in customer prices the code, case-insensitively');
select t_assert((price_cart_promo('CART10', (select j from cart_promo_items), 2500)
                 ->> 'discount_products')::bigint = 2000,
  'the discount is the backend number, ten percent of the items');
select t_assert(price_cart_promo('NOPE', (select j from cart_promo_items), 2500)
                ->> 'error' = 'not_found',
  'an unknown code is refused by the same engine');
select t_assert(price_cart_promo('NOPE', (select j from cart_promo_items), 2500)
                ? 'promo_id' = false,
  'a refused code carries no promo id');

-- signed out: nothing to price for
select set_config('request.jwt.claims', '{}', false);
select t_assert(price_cart_promo('CART10', (select j from cart_promo_items), 2500)
                ->> 'error' = 'not_signed_in',
  'a guest gets not_signed_in, because a guest cannot order');
rollback;
