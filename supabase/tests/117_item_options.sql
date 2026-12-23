-- 0164-0171: item options. The server prices a configured line in one place,
-- refuses a selection the item does not sell, records what was chosen, and lets
-- a vendor propose choices through the approval queue.
--
-- Runs as the authenticated role, flat fee mode, and rolls back.
begin;
-- the scratch database's auth.uid() answers null; make it read the claims the
-- way the real one does, so these assertions run as a signed-in customer
do $fn$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant usage on schema auth to authenticated;
  end if;
  create or replace function auth.uid() returns uuid language sql stable as $body$
    select coalesce(
      nullif(current_setting('request.jwt.claim.sub', true), ''),
      nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
  $body$;
exception when insufficient_privilege then
  null;
end $fn$;

grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values
  ('fc300000-0000-4000-8000-000000000001'),  -- customer
  ('fc300000-0000-4000-8000-000000000002'),  -- vendor owner
  ('fc300000-0000-4000-8000-000000000003');  -- admin
insert into users (id, auth_provider, profile_complete) values
  ('fc300000-0000-4000-8000-000000000001', 'google', true),
  ('fc300000-0000-4000-8000-000000000002', 'google', true),
  ('fc300000-0000-4000-8000-000000000003', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fc300000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into addresses (id, user_id, line, phone, location) values
  ('fca00000-0000-4000-8000-000000000001', 'fc300000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fcb00000-0000-4000-8000-000000000001', 'restaurant', 'op-a',
   '{"ar": "أوبشن", "en": "Options"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fcb10000-0000-4000-8000-000000000001', 'fcb00000-0000-4000-8000-000000000001', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fcb10000-0000-4000-8000-000000000001', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fcb00000-0000-4000-8000-000000000001', 'fc300000-0000-4000-8000-000000000002', 'owner');

insert into items (id, vendor_id, name, image_key) values
  ('fcc00000-0000-4000-8000-000000000001', 'fcb00000-0000-4000-8000-000000000001',
   '{"ar": "شاورما", "en": "Shawarma"}', null);
insert into item_variants (id, item_id, label, price) values
  ('fcd00000-0000-4000-8000-000000000001', 'fcc00000-0000-4000-8000-000000000001',
   '{"ar": "صغير", "en": "Small"}', 10000),
  ('fcd00000-0000-4000-8000-000000000002', 'fcc00000-0000-4000-8000-000000000001',
   '{"ar": "كبير", "en": "Large"}', 14000);

-- one extra group (any number, at most two) and one required choice
insert into option_groups (id, vendor_id, name, kind, min_select, max_select) values
  ('fce00000-0000-4000-8000-000000000001', 'fcb00000-0000-4000-8000-000000000001',
   '{"ar": "إضافات", "en": "Extras"}', 'extra', 0, 2),
  ('fce00000-0000-4000-8000-000000000002', 'fcb00000-0000-4000-8000-000000000001',
   '{"ar": "درجة التسوية", "en": "How it is cooked"}', 'choice', 0, 1);
insert into item_option_groups (item_id, group_id, sort_order) values
  ('fcc00000-0000-4000-8000-000000000001', 'fce00000-0000-4000-8000-000000000001', 1),
  ('fcc00000-0000-4000-8000-000000000001', 'fce00000-0000-4000-8000-000000000002', 2);
insert into options (id, group_id, name, price, is_available, sort_order) values
  ('fcf00000-0000-4000-8000-000000000001', 'fce00000-0000-4000-8000-000000000001',
   '{"ar": "جبنة", "en": "Cheese"}', 500, true, 1),
  ('fcf00000-0000-4000-8000-000000000002', 'fce00000-0000-4000-8000-000000000001',
   '{"ar": "تومية", "en": "Garlic"}', 300, true, 2),
  ('fcf00000-0000-4000-8000-000000000003', 'fce00000-0000-4000-8000-000000000001',
   '{"ar": "حار", "en": "Spicy"}', 0, true, 3),
  ('fcf00000-0000-4000-8000-000000000004', 'fce00000-0000-4000-8000-000000000001',
   '{"ar": "نفد", "en": "Sold out extra"}', 200, false, 4),
  ('fcf00000-0000-4000-8000-000000000005', 'fce00000-0000-4000-8000-000000000002',
   '{"ar": "وسط", "en": "Medium"}', 0, true, 1),
  ('fcf00000-0000-4000-8000-000000000006', 'fce00000-0000-4000-8000-000000000002',
   '{"ar": "مستوي", "en": "Well done"}', 0, true, 2);
-- cheese costs more on the large one (0004 option_variant_prices)
insert into option_variant_prices (option_id, variant_id, price) values
  ('fcf00000-0000-4000-8000-000000000001', 'fcd00000-0000-4000-8000-000000000002', 700);

-- a group on another item only, for the "this item does not sell it" refusal
insert into option_groups (id, vendor_id, name, kind, min_select, max_select) values
  ('fce00000-0000-4000-8000-000000000003', 'fcb00000-0000-4000-8000-000000000001',
   '{"ar": "مشروب إضافي", "en": "Side drink"}', 'extra', 0, null);
insert into options (id, group_id, name, price) values
  ('fcf00000-0000-4000-8000-000000000007', 'fce00000-0000-4000-8000-000000000003',
   '{"ar": "كولا", "en": "Cola"}', 1000);

-- an item with no choices at all: the old client's line
insert into items (id, vendor_id, name) values
  ('fcc00000-0000-4000-8000-000000000002', 'fcb00000-0000-4000-8000-000000000001', '{"ar": "بيبسي"}');
insert into item_variants (id, item_id, label, price) values
  ('fcd00000-0000-4000-8000-000000000003', 'fcc00000-0000-4000-8000-000000000002', '{}', 1500);

select set_config('request.jwt.claims', '{"sub":"fc300000-0000-4000-8000-000000000001"}', false);

-- 1. the item page's price is the server's, per variant, with the override
select t_assert((price_item_line('fcd00000-0000-4000-8000-000000000001',
                                 array['fcf00000-0000-4000-8000-000000000001'::uuid]) ->> 'unit_price')::bigint = 10500,
  'small + cheese is 10000 + 500');
select t_assert((price_item_line('fcd00000-0000-4000-8000-000000000002',
                                 array['fcf00000-0000-4000-8000-000000000001'::uuid]) ->> 'unit_price')::bigint = 14700,
  'large + cheese uses the variant override: 14000 + 700');
select t_assert((price_item_line('fcd00000-0000-4000-8000-000000000001',
                                 array['fcf00000-0000-4000-8000-000000000001'::uuid,
                                       'fcf00000-0000-4000-8000-000000000003'::uuid]) ->> 'unit_price')::bigint = 10500,
  'a free extra adds nothing');
select t_assert((price_item_line('fcd00000-0000-4000-8000-000000000001') ->> 'unit_price')::bigint = 10000,
  'no options prices the variant alone');
select t_assert(jsonb_array_length(price_item_line('fcd00000-0000-4000-8000-000000000001',
    array['fcf00000-0000-4000-8000-000000000001'::uuid]) -> 'options') = 1,
  'the answer names the option it priced');
select t_assert(price_item_line('fcd00000-0000-4000-8000-000000000001') ->> 'item_name' is not null,
  'the answer carries the item name for the screen');

-- 2. the refusals, each its own code
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-000000000001', array['fcf00000-0000-4000-8000-000000000004'::uuid])$q$)
  = 'price_item_line:option_unavailable', 'a switched-off option is refused');
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-000000000001', array['fcf00000-0000-4000-8000-000000000007'::uuid])$q$)
  = 'price_item_line:option_unknown', 'an option of a group this item does not offer is refused');
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-000000000001', array['fcf00000-0000-4000-8000-000000000001'::uuid, 'fcf00000-0000-4000-8000-000000000001'::uuid])$q$)
  = 'price_item_line:option_duplicate', 'the same option twice is refused, not charged twice');
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-000000000001', array['fcf00000-0000-4000-8000-000000000005'::uuid, 'fcf00000-0000-4000-8000-000000000006'::uuid])$q$)
  = 'price_item_line:group_max', 'two answers to a choice group is refused');
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-000000000001', array['fcf00000-0000-4000-8000-000000000001'::uuid, 'fcf00000-0000-4000-8000-000000000002'::uuid, 'fcf00000-0000-4000-8000-000000000003'::uuid])$q$)
  = 'price_item_line:group_max', 'more than max_select is refused');
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-0000000000ff', array[]::uuid[])$q$)
  = 'price_item_line:item_not_found', 'an item the customer cannot see is not priced');

-- 3. two lines of one variant with different choices stay two lines, priced
create temp table io_placed as
  select place_order(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,
       "options":["fcf00000-0000-4000-8000-000000000001"]},
      {"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":2,
       "options":["fcf00000-0000-4000-8000-000000000002"]},
      {"variant_id":"fcd00000-0000-4000-8000-000000000003","quantity":1}]'::jsonb,
    null, 'delivery', 'fca00000-0000-4000-8000-0000000000e1') as id;

select t_assert((select count(*) from order_items
                  where part_id in (select id from order_parts where order_id = (select id from io_placed))) = 3,
  'the same variant with two different choices is two lines, plus the plain one');
select t_assert((select sum(unit_price * quantity) from order_items
                  where part_id in (select id from order_parts where order_id = (select id from io_placed))) = 10500 + 10300 * 2 + 1500,
  'the order items total is the priced selection, not the bare variant');
select t_assert((select items_total from orders where id = (select id from io_placed)) = 10500 + 20600 + 1500,
  'orders.items_total carries the option add-ons');
select t_assert((select jsonb_array_length(options) from order_items
                  where part_id in (select id from order_parts where order_id = (select id from io_placed))
                    and unit_price = 10300) = 1,
  'the line remembers one chosen option');
select t_assert((select (options -> 0 ->> 'price')::bigint from order_items
                  where part_id in (select id from order_parts where order_id = (select id from io_placed))
                    and unit_price = 10300) = 300,
  'the line remembers the add-on it was charged');
select t_assert((select (options -> 0 -> 'name') ->> 'ar' from order_items
                  where part_id in (select id from order_parts where order_id = (select id from io_placed))
                    and unit_price = 10300) = 'تومية',
  'the line remembers the option name in Arabic');
select t_assert((select jsonb_array_length(options) from order_items
                  where part_id in (select id from order_parts where order_id = (select id from io_placed))
                    and unit_price = 1500) = 0,
  'a plain line records no options');

-- 4. quote_cart answers per line from the same resolver
select t_assert((quote_cart(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,
       "options":["fcf00000-0000-4000-8000-000000000001"]},
      {"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":2,
       "options":["fcf00000-0000-4000-8000-000000000002"]}]'::jsonb) ->> 'items_total')::bigint
  = 10500 + 20600, 'the quote total is the priced selection');
select t_assert(jsonb_array_length(quote_cart(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,
       "options":["fcf00000-0000-4000-8000-000000000001"]},
      {"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":2,
       "options":["fcf00000-0000-4000-8000-000000000002"]}]'::jsonb) -> 'lines') = 2,
  'the quote answers one line per selection');
select t_assert((quote_cart(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,
       "options":["fcf00000-0000-4000-8000-000000000001"]}]'::jsonb)
    -> 'lines' -> 0 ->> 'unit_price')::bigint = 10500,
  'the quote line carries the priced unit');

-- 5. place_order refuses an illegal selection, with its own codes
select t_assert(t_ms($q$select place_order(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,
       "options":["fcf00000-0000-4000-8000-000000000005","fcf00000-0000-4000-8000-000000000006"]}]'::jsonb,
    null, 'delivery', 'fca00000-0000-4000-8000-0000000000e2')$q$)
  = 'place_order:options_invalid', 'an over-answered choice group never places an order');
select t_assert(t_ms($q$select place_order(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,
       "options":["fcf00000-0000-4000-8000-000000000004"]}]'::jsonb,
    null, 'delivery', 'fca00000-0000-4000-8000-0000000000e3')$q$)
  = 'place_order:option_unavailable', 'a switched-off option never places an order');
select t_assert(t_ms($q$select place_order(
    'fca00000-0000-4000-8000-000000000001',
    '[{"variant_id":"fcd00000-0000-4000-8000-000000000001","quantity":1,"options":"cheese"}]'::jsonb,
    null, 'delivery', 'fca00000-0000-4000-8000-0000000000e4')$q$)
  = 'place_order:invalid_lines', 'options that are not a list of ids are refused as a bad line');

-- 6. a vendor proposes choices and an admin approves them (0168, 0169, 0171)
select set_config('request.jwt.claims', '{"sub":"fc300000-0000-4000-8000-000000000002"}', false);
create temp table io_edit as
  select submit_item_options_edit('fcc00000-0000-4000-8000-000000000002',
    '[{"name":{"ar":"الحجم","en":"Size"},"kind":"choice","min_select":1,"max_select":1,
       "options":[{"name":{"ar":"عادي","en":"Regular"},"price":0},
                  {"name":{"ar":"كبير","en":"Big"},"price":1000}]}]'::jsonb) as id;
select t_assert((select count(*) from item_edits where id = (select id from io_edit) and status = 'pending') = 1,
  'a vendor proposal waits in the approval queue');
select t_assert((select count(*) from option_groups where vendor_id = 'fcb00000-0000-4000-8000-000000000001') = 3,
  'a pending proposal writes no option group yet');
select t_assert(t_ms($q$select submit_item_options_edit('fcc00000-0000-4000-8000-000000000002', '[{"kind":"choice"}]'::jsonb)$q$)
  = 'submit_item_options_edit:invalid_groups', 'a group with no name is refused before the queue');
select set_config('request.jwt.claims', '{"sub":"fc300000-0000-4000-8000-000000000003"}', false);
select approve_item_edit((select id from io_edit));
select t_assert((select count(*) from option_groups where vendor_id = 'fcb00000-0000-4000-8000-000000000001') = 4,
  'approval creates the group');
select t_assert((select count(*) from options o join option_groups g on g.id = o.group_id
                  where g.name ->> 'en' = 'Size') = 2, 'approval creates its options');
select t_assert(t_ms($q$select price_item_line('fcd00000-0000-4000-8000-000000000003', array[]::uuid[])$q$)
  = 'price_item_line:group_min', 'a required group with no answer is refused');
select t_assert((price_item_line('fcd00000-0000-4000-8000-000000000003',
    (select array_agg(o.id) from options o join option_groups g on g.id = o.group_id
      where g.name ->> 'en' = 'Size' and o.name ->> 'en' = 'Big')) ->> 'unit_price')::bigint = 2500,
  'the approved choice prices through the same resolver');

-- 7. a photo rides the same approval and lands on the item (0168, 0170)
select set_config('request.jwt.claims', '{"sub":"fc300000-0000-4000-8000-000000000003"}', false);
insert into item_edits (vendor_id, proposed, status) values
  ('fcb00000-0000-4000-8000-000000000001',
   '{"name":{"ar":"بيبسي بارد"},"photo_ref":"menus/fcb00000-0000-4000-8000-000000000001/0b0b0b0b-1111-2222-3333-444444444444.jpg",
     "variants":[{"label":{},"price":1500}]}', 'pending');
select approve_item_edit((select id from item_edits
                           where proposed ? 'photo_ref' and status = 'pending' limit 1));
select t_assert((select image_key from items where name ->> 'ar' = 'بيبسي بارد')
  = 'menus/fcb00000-0000-4000-8000-000000000001/0b0b0b0b-1111-2222-3333-444444444444.jpg',
  'an approved item keeps the photo the vendor sent');
select t_assert(not menu_photo_key_ok('../../etc/passwd'), 'a key that is not a stored photo is refused');

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
