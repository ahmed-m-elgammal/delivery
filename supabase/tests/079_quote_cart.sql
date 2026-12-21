-- 0079: quote_cart. The cart's fee must be the fee place_order charges, in every
-- fee mode. Each block quotes, then places the same cart, and compares. Rolls
-- back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values ('9f300000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('9f300000-0000-4000-8000-000000000001', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('9f3a0000-0000-4000-8000-000000000001', '9f300000-0000-4000-8000-000000000001',
   'Quote street', '01000000031', ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('9f3b0000-0000-4000-8000-000000000001', 'restaurant', 'quote-vendor',
   '{"en": "Quote Grill", "ar": "مشويات الحسبة"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, is_active, location) values
  ('9f3c0000-0000-4000-8000-000000000001', '9f3b0000-0000-4000-8000-000000000001',
   'Main', true, ST_GeogFromText('SRID=4326;POINT(33.82 31.14)'));
-- the vendor has to be open when place_order runs below, or it refuses with
-- vendor_closed: open around the clock, like the demo seed's branch
insert into branch_hours (branch_id, weekday, opens, closes)
  select '9f3c0000-0000-4000-8000-000000000001', d, time '00:00', time '00:00'
    from generate_series(0, 6) d;
insert into items (id, vendor_id, name, is_available) values
  ('9f3d0000-0000-4000-8000-000000000001', '9f3b0000-0000-4000-8000-000000000001',
   '{"en": "Mixed grill", "ar": "مشويات مشكلة"}', true);
insert into item_variants (id, item_id, label, price) values
  ('9f3e0000-0000-4000-8000-000000000001', '9f3d0000-0000-4000-8000-000000000001',
   '{"en": "One"}', 9000);

select set_config('request.jwt.claims',
  '{"sub":"9f300000-0000-4000-8000-000000000001"}', false);

-- flat mode: the fee is the base, and the order charges the same
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '500' where key = 'per_km_rate';
update settings set value = '1.3' where key = 'distance_factor';
update settings set value = null where key = 'delivery_range_km';

select t_assert(
  (quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb)
    ->> 'items_total')::bigint = 18000,
  'the quote prices the cart from the live variant price, never from the client');
select t_assert(
  (quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb)
    ->> 'delivery_fee')::bigint = 2500,
  'flat mode quotes the base delivery fee');
select t_assert(
  (quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb)
    ->> 'total')::bigint = 20500,
  'the quoted total is items plus the fee, in piasters');
select t_assert(
  (quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb)
    ->> 'mode') = 'flat',
  'the quote says which fee mode it priced');

-- per-distance mode: the quote follows the distance the way the order does
update settings set value = '"per_distance"' where key = 'delivery_fee_mode';
select t_assert(
  (quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb)
    ->> 'delivery_fee')::bigint > 2500,
  'per-distance mode quotes more than the flat base once the address is away');

-- the quote and the order agree, which is the whole point of the function
do $$
declare
  v_quote bigint := (quote_cart(null,
    '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb)
    ->> 'delivery_fee')::bigint;
  v_order uuid := place_order(
    '9f3a0000-0000-4000-8000-000000000001',
    '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":2}]'::jsonb);
  v_charged bigint;
begin
  select delivery_fee_total into v_charged from orders where id = v_order;
  perform t_assert(v_charged = v_quote,
    'the fee the quote showed is the fee place_order charged');
end $$;

-- pickup: collected, so no fee at all (0045)
select t_assert(
  (quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":1}]'::jsonb,
     'pickup') ->> 'delivery_fee')::bigint = 0,
  'a pickup quote carries no delivery fee');

-- guards
do $$
begin
  begin
    perform quote_cart(null, '[]'::jsonb);
    perform t_assert(false, 'an empty cart is refused');
  exception when others then
    perform t_assert(sqlerrm = 'quote_cart:invalid_lines', 'an empty cart is refused with its own code');
  end;
  begin
    perform quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-0000000000ff","quantity":1}]'::jsonb);
    perform t_assert(false, 'a variant that does not exist is refused');
  exception when others then
    perform t_assert(sqlerrm = 'quote_cart:item_unavailable',
      'a variant that does not exist is refused with its own code');
  end;
  begin
    perform set_config('request.jwt.claims', '{}', true);
    perform quote_cart(null, '[{"variant_id":"9f3e0000-0000-4000-8000-000000000001","quantity":1}]'::jsonb);
    perform t_assert(false, 'a guest is refused');
  exception when others then
    perform t_assert(sqlerrm = 'quote_cart:not_signed_in', 'a guest is refused with its own code');
  end;
end $$;

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '"flat"'::jsonb where key = 'delivery_fee_mode';
rollback;
