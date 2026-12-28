-- 0366: place_order holds the total the customer was shown.
--
-- What this file proves:
--   * the eight-argument call with the total the customer saw places the order;
--   * the same call with a total the server did not compute is refused with
--     place_order:total_moved, the error's detail is the server's own total, and
--     no order row is left behind;
--   * the six- and seven-argument calls still place exactly as they did, with no
--     expectation and no check, so a build already on a phone is untouched;
--   * a replayed idempotency key is handed back without the check, even when the
--     expected total no longer matches, because the order it names was priced
--     and accepted when it was created and refusing the retry would strand it;
--   * an applied code is inside the compared total: the number with the
--     discount is accepted and the number without it is refused.
--
-- Self-contained on the f8366 prefix, rolls back, creates no temp tables.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- the assertions below depend on these, so they are set rather than inherited
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';
update settings set value = '5' where key = 'cancel_window_min';

insert into auth.users (id) values
  ('f8366000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged) values
  ('f8366000-0000-4000-8000-000000000001', 'google', true, false, false);
insert into addresses (id, user_id, line, phone, location) values
  ('f8366a00-0000-4000-8000-000000000001', 'f8366000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f8366b00-0000-4000-8000-000000000001', 'restaurant', 'po366', '{"ar": "أ", "en": "A"}',
   'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug = 'po366';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug = 'po366';
insert into items (id, vendor_id, name, is_available, sold_by_weight) values
  ('f8366c00-0000-4000-8000-000000000001', 'f8366b00-0000-4000-8000-000000000001',
   '{"ar": "بيتزا"}', true, false);
insert into item_variants (id, item_id, label, price, is_available) values
  ('f8366d00-0000-4000-8000-000000000001', 'f8366c00-0000-4000-8000-000000000001',
   '{"ar": "وسط"}', 10000, true);

-- ten percent off the products, so the compared total carries a discount
-- reusable on purpose: this file uses the code twice for the same customer, and
-- the default single_use would refuse the second call with promo_already_used
-- before the total was ever compared
insert into promos (code, source, applies_to, discount_type, value, starts_at,
                    expires_at, status, funded_by, reuse_mode)
values ('PO366', 'platform', 'products', 'percent', 10, now() - interval '1 day',
        now() + interval '1 day', 'active', 'platform', 'reusable_until_expiry');

-- the error a call raises, or 'ok' when it placed
create or replace function t_366_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_366_err(text) to authenticated;

-- the same call, keeping the server's detail for the assertion below. The
-- detail is not a variable PL/pgSQL has: it is read out of the error with
-- get stacked diagnostics, inside the handler that caught it.
create or replace function t_366_detail(p_sql text) returns text
language plpgsql as $f$
declare
  v_detail text;
begin
  execute p_sql;
  return null;
exception when sqlstate 'P0001' then
  get stacked diagnostics v_detail = pg_exception_detail;
  return v_detail;
end $f$;
grant execute on function t_366_detail(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims',
                  '{"sub":"f8366000-0000-4000-8000-000000000001"}', false);

-- the cart as the quote priced it: 2 x 10000 + 2500 fee = 22500
select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 2}]'::jsonb,
    null, 'delivery', null, null, null, 22500::bigint)$q$) = 'ok',
  'the total the customer saw is accepted');

select t_assert(
  (select count(*) from orders
    where customer_id = 'f8366000-0000-4000-8000-000000000001') = 1,
  'and the order exists');

-- a total the server never computed is refused, and nothing is left behind
select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 2}]'::jsonb,
    null, 'delivery', null, null, null, 20000::bigint)$q$) = 'place_order:total_moved',
  'a total that moved is refused');

select t_assert(
  t_366_detail($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 2}]'::jsonb,
    null, 'delivery', null, null, null, 20000::bigint)$q$) = '22500',
  'and the refusal carries the server''s own total');

select t_assert(
  (select count(*) from orders
    where customer_id = 'f8366000-0000-4000-8000-000000000001') = 1,
  'a refused order leaves no row');

-- and no number either: a refusal must not consume an order number
create temp table seq366 (before bigint, after bigint);
grant all on seq366 to authenticated;
insert into seq366 select last_value, last_value from orders_order_no_seq;

select t_366_err($q$select place_order(
  'f8366a00-0000-4000-8000-000000000001',
  '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  null, 'delivery', null, null, null, 1::bigint)$q$);

update seq366 set after = (select last_value from orders_order_no_seq);
select t_assert(
  (select before = after from seq366),
  'a refused placement burns no order number');

-- the code is inside the compared total: 22500 - 10% of 20000 = 20500
select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 2}]'::jsonb,
    'PO366', 'delivery', null, null, null, 20500::bigint)$q$) = 'ok',
  'a total with the code''s discount is accepted');

select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 2}]'::jsonb,
    'PO366', 'delivery', null, null, null, 22500::bigint)$q$) = 'place_order:total_moved',
  'the total without the discount is refused');

-- an old build: six and seven arguments, no expectation, no check
select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb)$q$) = 'ok',
  'the six-argument call still places');

select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, null)$q$) = 'ok',
  'the seven-argument call still places');

-- a replayed key is handed back, whatever the expected total now says: the
-- order it names was priced and accepted when it was created, and refusing the
-- retry would leave the customer with an order they cannot see
select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', 'k366', null, null, 12500::bigint)$q$) = 'ok',
  'the first call with a key places');

select t_assert(
  t_366_err($q$select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', 'k366', null, null, 99000::bigint)$q$) = 'ok',
  'a replay with a different total is handed back, not refused');

-- ---------------------------------------------------------------------------
-- a multi-vendor cart, end to end, through all three arities
--
-- Multi-vendor is the flow the change sits in front of: the fee is measured
-- between the shops, the order gets one row per vendor, and the total is the
-- one the quote showed. So a second shop goes in here, and the expected total
-- is not written by hand: it is read out of quote_cart, which is the number the
-- customer is shown, so the assertion is the contract itself.
-- ---------------------------------------------------------------------------
-- back to the owner for the fixture: the session has been authenticated since
-- the first assertions, and vendors is written by no app role
reset role;

update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f8366b00-0000-4000-8000-000000000002', 'restaurant', 'po366b',
   '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug = 'po366b';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug = 'po366b';
insert into items (id, vendor_id, name, is_available, sold_by_weight) values
  ('f8366c00-0000-4000-8000-000000000002', 'f8366b00-0000-4000-8000-000000000002',
   '{"ar": "شاي"}', true, false);
insert into item_variants (id, item_id, label, price, is_available) values
  ('f8366d00-0000-4000-8000-000000000002', 'f8366c00-0000-4000-8000-000000000002',
   '{"ar": "وسط"}', 8000, true);

-- order_code is what a screen prints, and it is not an app-callable function
grant execute on function order_code(uuid) to authenticated;

set role authenticated;

create temp table made366 (id uuid, form text);
grant all on made366 to authenticated;

-- the eight-argument form, with the quote's own total for a two-shop cart
insert into made366
select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1},
      {"variant_id": "f8366d00-0000-4000-8000-000000000002", "quantity": 2}]'::jsonb,
    null, 'delivery', null, null, null,
    (select (quote_cart(
        'f8366a00-0000-4000-8000-000000000001',
        '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1},
          {"variant_id": "f8366d00-0000-4000-8000-000000000002", "quantity": 2}]'::jsonb,
        'delivery') ->> 'total')::bigint)),
  'eight';

select t_assert(
  (select count(*) from made366 where form = 'eight') = 1,
  'a two-shop cart places through the guarded call');

select t_assert(
  (select count(*) from order_parts p
    where p.order_id = (select id from made366 where form = 'eight')) = 2,
  'and the order carries one bag per shop');

select t_assert(
  (select o.total_payable from orders o
    where o.id = (select id from made366 where form = 'eight'))
  = (select (quote_cart(
        'f8366a00-0000-4000-8000-000000000001',
        '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1},
          {"variant_id": "f8366d00-0000-4000-8000-000000000002", "quantity": 2}]'::jsonb,
        'delivery') ->> 'total')::bigint),
  'and it is charged the total the quote showed');

select t_assert(
  (select o.order_no is not null from orders o
    where o.id = (select id from made366 where form = 'eight')),
  'the order carries its own number');

select t_assert(
  (select order_code(o.id)
          = 'MK-' || lpad(o.order_no::text,
                          greatest(6, length(o.order_no::text)), '0')
     from orders o where o.id = (select id from made366 where form = 'eight')),
  'and the code a screen prints comes from that number');

-- the same two-shop cart through the calls already on phones
insert into made366
select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1},
      {"variant_id": "f8366d00-0000-4000-8000-000000000002", "quantity": 2}]'::jsonb),
  'six';

insert into made366
select place_order(
    'f8366a00-0000-4000-8000-000000000001',
    '[{"variant_id": "f8366d00-0000-4000-8000-000000000001", "quantity": 1},
      {"variant_id": "f8366d00-0000-4000-8000-000000000002", "quantity": 2}]'::jsonb,
    null, 'delivery', null, null, null),
  'seven';

select t_assert(
  (select count(*) from made366 where form in ('six', 'seven')) = 2,
  'the six- and seven-argument calls still place a two-shop cart');

select t_assert(
  (select count(*) from order_parts p
    where p.order_id in (select id from made366 where form in ('six', 'seven'))) = 4,
  'each of them carries both bags');

select t_assert(
  (select count(*) from orders o
    where o.id in (select id from made366 where form in ('six', 'seven'))
      and o.order_no is not null
      and order_code(o.id) = 'MK-' || lpad(o.order_no::text,
            greatest(6, length(o.order_no::text)), '0')) = 2,
  'and each carries its own number and the code printed from it');

rollback;
