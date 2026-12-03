-- promo validation and pricing (rules-v1 section 2)
insert into vendors (id, type_code, slug, name, status) values
  ('21212121-2121-2121-2121-212121212121', 'market', 'test-market',
   '{"ar": "ماركت", "en": "Market"}', 'active');
insert into auth.users (id) values ('55555555-5555-5555-5555-555555555555');
insert into users (id, auth_provider) values ('55555555-5555-5555-5555-555555555555', 'google');

-- 10% platform promo on products, single use
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('22222222-2222-2222-2222-222222222222', 'SAVE10', 'platform', 'products', 'percent', 10,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');

select t_assert((price_promo('save10', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'discount_products')::bigint = 1000,
  'percent promo on products, case-insensitive code');

-- vendor discount first, then the code on the new total (Q10):
-- (10000 - 2000) x 10% = 800
select t_assert((price_promo('SAVE10', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500, 2000)
  ->> 'discount_products')::bigint = 800,
  'vendor discount applies before the promo');

-- fixed promo never takes the total below zero (Q55)
insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('BIG500', 'platform', 'products', 'fixed', 50000,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
select t_assert((price_promo('BIG500', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'discount_products')::bigint = 10000,
  'fixed promo clamps at the items total');

-- free delivery promo discounts the fee only
insert into promos (code, source, applies_to, discount_type, starts_at, expires_at, status, funded_by)
values ('FREEDLV', 'platform', 'delivery_fee', 'free_delivery',
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
select t_assert((price_promo('FREEDLV', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'discount_delivery')::bigint = 2500,
  'free delivery promo covers the fee');

-- vendor promo applies only to that vendor's items
insert into vendors (id, type_code, slug, name, status) values
  ('23232323-2323-2323-2323-232323232323', 'store', 'test-store',
   '{"ar": "محل", "en": "Store"}', 'active');
insert into promos (code, source, vendor_id, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('VEND20', 'vendor', '21212121-2121-2121-2121-212121212121', 'products', 'percent', 20,
        now() - interval '1 day', now() + interval '1 day', 'active', 'vendor');
select t_assert((price_promo('VEND20', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000},
    {"vendor_id": "23232323-2323-2323-2323-232323232323", "line_total": 4000}]', 2500)
  ->> 'discount_products')::bigint = 2000,
  'vendor promo discounts only that vendor''s items');

-- single use per customer
insert into orders (id, customer_id) values
  ('24242424-2424-2424-2424-242424242424', '55555555-5555-5555-5555-555555555555');
insert into promo_uses (promo_id, user_id, order_id, amount)
values ('22222222-2222-2222-2222-222222222222', '55555555-5555-5555-5555-555555555555',
        '24242424-2424-2424-2424-242424242424', 1000);
select t_assert((price_promo('SAVE10', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'error') = 'already_used',
  'single-use promo cannot be used twice by one customer');

-- expired promo
insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('OLD10', 'platform', 'products', 'percent', 10,
        now() - interval '10 days', now() - interval '1 day', 'active', 'platform');
select t_assert((price_promo('OLD10', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'error') = 'not_in_period',
  'an expired promo is outside its period');

-- max discount cap (Q54)
insert into promos (code, source, applies_to, discount_type, value, max_discount, starts_at, expires_at, status, funded_by)
values ('CAP50', 'platform', 'products', 'percent', 50, 3000,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
select t_assert((price_promo('CAP50', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'discount_products')::bigint = 3000,
  'max discount caps the promo');

-- reusable until expiry stays allowed after a use
insert into promos (id, code, source, applies_to, discount_type, value, reuse_mode, starts_at, expires_at, status, funded_by)
values ('25252525-2525-2525-2525-252525252525', 'AGAIN5', 'platform', 'products', 'percent', 5,
        'reusable_until_expiry', now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
insert into promo_uses (promo_id, user_id, order_id, amount)
values ('25252525-2525-2525-2525-252525252525', '55555555-5555-5555-5555-555555555555',
        '24242424-2424-2424-2424-242424242424', 500);
select t_assert((price_promo('AGAIN5', '55555555-5555-5555-5555-555555555555',
  '[{"vendor_id": "21212121-2121-2121-2121-212121212121", "line_total": 10000}]', 2500)
  ->> 'valid')::boolean,
  'reusable promo works again until it expires');
