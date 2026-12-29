-- 0369: a supermarket sells by the kilo, end to end on the server.
--
-- The defect (production audit, 28 Dec 2026): a weighed item is dropped from
-- the catalog and, when one reaches checkout, place_order refuses the whole
-- order with weight_item_not_supported and no explanation. This file is the
-- server half of the fix, and it is written to fail before it:
--
--   * the quote prices a weighed line by the kilo, not by the item: 4500/kg at
--     500 g is 2250, and the line, the items total and the total agree;
--   * the price rounds half up, once (4502/kg at 250 g is 1125.5 -> 1126);
--   * a mixed cart prices a weighed line and a plain line the same way;
--   * place_order places the order the quote priced, stores what was weighed
--     (ordered_grams) and the estimate, and charges the same number the
--     customer saw (0366's guard is given the quote's own total);
--   * a weighed line that genuinely cannot be priced is refused with a code the
--     app can say in words, in both languages: weight_amount_required,
--     weight_amount_invalid, weight_price_missing - and never with the old
--     weight_item_not_supported silence;
--   * price_item_line answers the same number the quote does, so the item page
--     and the cart cannot disagree.
--
-- Self-contained on the f8367 prefix, rolls back, creates no permanent tables.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- the assertions below depend on these, so they are set rather than inherited
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values ('f8367000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged) values
  ('f8367000-0000-4000-8000-000000000001', 'google', true, false, false);
insert into addresses (id, user_id, line, phone, location) values
  ('f8367a00-0000-4000-8000-000000000001', 'f8367000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

-- a market: one weighed item with three amounts, one plain item, and the two
-- broken shapes a weighed line can meet (no price per kilo, no amounts at all)
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f8367b00-0000-4000-8000-000000000001', 'supermarket', 'po367',
   '{"ar": "سوق", "en": "Market"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug = 'po367';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug = 'po367';

insert into items (id, vendor_id, name, is_available, sold_by_weight, price_per_kg) values
  ('f8367c00-0000-4000-8000-000000000001', 'f8367b00-0000-4000-8000-000000000001',
   '{"ar": "رز", "en": "Rice"}', true, true, 4500),
  ('f8367c00-0000-4000-8000-000000000002', 'f8367b00-0000-4000-8000-000000000001',
   '{"ar": "شاي", "en": "Tea"}', true, false, null),
  ('f8367c00-0000-4000-8000-000000000003', 'f8367b00-0000-4000-8000-000000000001',
   '{"ar": "زيت", "en": "Oil"}', true, true, null),
  ('f8367c00-0000-4000-8000-000000000004', 'f8367b00-0000-4000-8000-000000000001',
   '{"ar": "ملح", "en": "Salt"}', true, true, 3000),
  ('f8367c00-0000-4000-8000-000000000005', 'f8367b00-0000-4000-8000-000000000001',
   '{"ar": "بهارات", "en": "Spice"}', true, true, 4502);

-- a weighed item still has a variant row: it is what a line points at, and its
-- price is not what a weighed line is charged (the kilo price is)
insert into item_variants (id, item_id, label, price, is_available) values
  ('f8367d00-0000-4000-8000-000000000001', 'f8367c00-0000-4000-8000-000000000001',
   '{}', 0, true),
  ('f8367d00-0000-4000-8000-000000000002', 'f8367c00-0000-4000-8000-000000000002',
   '{}', 10000, true),
  ('f8367d00-0000-4000-8000-000000000003', 'f8367c00-0000-4000-8000-000000000003',
   '{}', 0, true),
  ('f8367d00-0000-4000-8000-000000000004', 'f8367c00-0000-4000-8000-000000000004',
   '{}', 0, true),
  ('f8367d00-0000-4000-8000-000000000005', 'f8367c00-0000-4000-8000-000000000005',
   '{}', 0, true);

insert into weight_options (id, item_id, grams, sort_order) values
  ('f8367e00-0000-4000-8000-0000000000a1', 'f8367c00-0000-4000-8000-000000000001', 250, 1),
  ('f8367e00-0000-4000-8000-0000000000a2', 'f8367c00-0000-4000-8000-000000000001', 500, 2),
  ('f8367e00-0000-4000-8000-0000000000a3', 'f8367c00-0000-4000-8000-000000000001', 1000, 3),
  ('f8367e00-0000-4000-8000-0000000000a5', 'f8367c00-0000-4000-8000-000000000005', 250, 1);

-- the error a call raises, or 'ok' when it returned
create or replace function t_367_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_367_err(text) to authenticated;

-- the quote for one line shape, as the cart would send it
create or replace function t_367_quote(p_lines jsonb) returns jsonb
language sql security definer set search_path = public, pg_temp as $f$
  select quote_cart('f8367a00-0000-4000-8000-000000000001', p_lines, 'delivery');
$f$;
grant execute on function t_367_quote(jsonb) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub": "f8367000-0000-4000-8000-000000000001"}', false);

-- ---------------------------------------------------------------------------
-- 1. the quote prices a weighed line by the kilo
-- ---------------------------------------------------------------------------
select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)
     ->> 'items_total')::bigint = 2250,
  '500 g of rice at 4500 a kilo is 2250, not the variant price of 0');

select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a3"}]'::jsonb)
     ->> 'items_total')::bigint = 4500,
  'a kilo of rice is the kilo price');

select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)
     ->> 'total')::bigint = 4750,
  'the total is the weighed items plus the delivery fee');

-- the line carries what was weighed, so a cart can print "500 g" without
-- working anything out
select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)
     -> 'lines' -> 0 ->> 'grams')::int = 500,
  'the quote says how much was weighed');

select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)
     -> 'lines' -> 0 ->> 'unit_price')::bigint = 2250,
  'the line price is the weighed price');

-- 4502 x 250 g = 1125.5 piasters: half up, once, at the end
select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000005",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a5"}]'::jsonb)
     ->> 'items_total')::bigint = 1126,
  'a weighed price rounds half up');

-- a mixed cart: the weighed line by weight, the plain line by its price
select t_assert(
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"},
                {"variant_id": "f8367d00-0000-4000-8000-000000000002",
                 "quantity": 1}]'::jsonb) ->> 'items_total')::bigint = 12250,
  'a weighed line and a plain line add up the way each is priced');

-- ---------------------------------------------------------------------------
-- 1b. search prices a weighed item at its kilo price, not at zero
--
-- The search card was the one customer surface still doing its own arithmetic:
-- it took the cheapest variant's price, and a weighed item's variant is a row a
-- line points at, priced zero. The supermarket's rice read "0.00 EGP" on the
-- search card (reviewer fault A1).
-- ---------------------------------------------------------------------------
select t_assert(
  (select price from search_dishes('رز') where item_id = 'f8367c00-0000-4000-8000-000000000001')
    = 4500,
  'search prices rice at its kilo price, not at the anchor variant''s zero');

select t_assert(
  (select sold_by_weight from search_dishes('رز')
    where item_id = 'f8367c00-0000-4000-8000-000000000001'),
  'and says the price is a kilo price, so the card can print the unit');

select t_assert(
  not exists (select 1 from search_dishes('زيت')
               where item_id = 'f8367c00-0000-4000-8000-000000000003'),
  'a weighed item with no kilo price is not offered in search at all');

-- ---------------------------------------------------------------------------
-- 2. the item page and the cart cannot disagree
-- ---------------------------------------------------------------------------
select t_assert(
  (price_item_line('f8367d00-0000-4000-8000-000000000001', '{}'::uuid[], 1,
                   'f8367e00-0000-4000-8000-0000000000a2') ->> 'unit_price')::bigint = 2250,
  'the item page prices 500 g of rice at the number the quote returns');

select t_assert(
  (price_item_line('f8367d00-0000-4000-8000-000000000001', '{}'::uuid[], 1,
                   'f8367e00-0000-4000-8000-0000000000a2') ->> 'line_total')::bigint = 2250,
  'and the line total is that number too');

select t_assert(
  (price_item_line('f8367d00-0000-4000-8000-000000000001', '{}'::uuid[], 1,
                   'f8367e00-0000-4000-8000-0000000000a2') ->> 'ordered_grams')::int = 500,
  'and it says how much was weighed');

-- ---------------------------------------------------------------------------
-- 3. an order with a weighed line is placed, not refused
-- ---------------------------------------------------------------------------
create temp table made367 (form text, id uuid);
grant all on made367 to authenticated;

insert into made367
select 'one bag',
  place_order(
  'f8367a00-0000-4000-8000-000000000001',
  '[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
     "quantity": 1,
     "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb,
  null, 'delivery', 'k367', null, null,
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 1,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)
     ->> 'total')::bigint);

select t_assert((select count(*) from made367 where form = 'one bag') = 1,
  'a cart with a weighed line places');

select t_assert(
  (select items_total from orders where id = (select id from made367 where form = 'one bag')) = 2250,
  'the order is charged the weighed price');

select t_assert(
  (select total_payable from orders where id = (select id from made367 where form = 'one bag')) = 4750,
  'and the total is the one the quote showed');

select t_assert(
  (select ordered_grams from order_items
    where part_id in (select id from order_parts
                       where order_id = (select id from made367 where form = 'one bag'))) = 500,
  'the order stores what was weighed');

select t_assert(
  (select estimated_total from order_items
    where part_id in (select id from order_parts
                       where order_id = (select id from made367 where form = 'one bag'))) = 2250,
  'and the estimate the customer saw');

select t_assert(
  (select line_total from order_items
    where part_id in (select id from order_parts
                       where order_id = (select id from made367 where form = 'one bag'))) = 2250,
  'and the line total is the same number');

-- two of the same amount is two of them, and the grams say so
insert into made367
select 'two bags',
  place_order(
  'f8367a00-0000-4000-8000-000000000001',
  '[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
     "quantity": 2,
     "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb,
  null, 'delivery', 'k367b', null, null,
  (t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001",
                 "quantity": 2,
                 "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)
     ->> 'total')::bigint);

select t_assert(
  (select ordered_grams from order_items
    where part_id in (select id from order_parts
                       where order_id = (select id from made367 where form = 'two bags'))) = 1000,
  'two bags of 500 g are a kilo on the order line');

select t_assert(
  (select line_total from order_items
    where part_id in (select id from order_parts
                       where order_id = (select id from made367 where form = 'two bags'))) = 4500,
  'and twice the weighed price');

-- a kilo price of zero is no price at all: items allows >= 0, so the resolver
-- has to refuse it, or a shop selling at zero gives the food away (A5)
reset role;
update items set price_per_kg = 0 where id = 'f8367c00-0000-4000-8000-000000000001';
insert into weight_options (id, item_id, grams, sort_order) values
  ('f8367e00-0000-4000-8000-0000000000b1', 'f8367c00-0000-4000-8000-000000000001', 2000, 4);
set role authenticated;

select t_assert(
  t_367_err($q$select t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001", "quantity": 1, "weight_option_id": "f8367e00-0000-4000-8000-0000000000b1"}]'::jsonb)$q$)
    = 'quote_cart:weight_price_missing',
  'a kilo price of zero is refused as a missing price, not sold for nothing');

reset role;
update items set price_per_kg = 4500 where id = 'f8367c00-0000-4000-8000-000000000001';
delete from weight_options where id = 'f8367e00-0000-4000-8000-0000000000b1';
set role authenticated;

-- ---------------------------------------------------------------------------
-- 4. a weighed line that cannot be priced says why, in a code the app can say
-- ---------------------------------------------------------------------------
select t_assert(
  t_367_err($q$select t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb)$q$)
    = 'quote_cart:weight_amount_required',
  'the quote asks for an amount when a weighed line has none');

select t_assert(
  t_367_err($q$select place_order('f8367a00-0000-4000-8000-000000000001', '[{"variant_id": "f8367d00-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb, null, 'delivery', 'k367c', null, null, null)$q$)
    = 'place_order:weight_amount_required',
  'and the order says the same thing, not the old silence');

select t_assert(
  t_367_err($q$select t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000002", "quantity": 1, "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)$q$)
    = 'ok',
  'an amount on a plain item is ignored rather than refused');

select t_assert(
  t_367_err($q$select t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000004", "quantity": 1, "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)$q$)
    = 'quote_cart:weight_amount_invalid',
  'an amount the item does not sell is refused as an amount, not as a missing item');

select t_assert(
  t_367_err($q$select place_order('f8367a00-0000-4000-8000-000000000001', '[{"variant_id": "f8367d00-0000-4000-8000-000000000004", "quantity": 1, "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb, null, 'delivery', 'k367d', null, null, null)$q$)
    = 'place_order:weight_amount_invalid',
  'and the order refuses it the same way');

select t_assert(
  t_367_err($q$select t_367_quote('[{"variant_id": "f8367d00-0000-4000-8000-000000000003", "quantity": 1, "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb)$q$)
    = 'quote_cart:weight_price_missing',
  'an item with no price per kilo is refused for the price, not for the amount');

select t_assert(
  t_367_err($q$select place_order('f8367a00-0000-4000-8000-000000000001', '[{"variant_id": "f8367d00-0000-4000-8000-000000000003", "quantity": 1, "weight_option_id": "f8367e00-0000-4000-8000-0000000000a2"}]'::jsonb, null, 'delivery', 'k367e', null, null, null)$q$)
    = 'place_order:weight_price_missing',
  'and the order says the same thing about the price');

-- nothing above left an order behind
select t_assert(
  (select count(*) from orders where customer_id = 'f8367000-0000-4000-8000-000000000001') = 2,
  'the refusals placed nothing');

rollback;
