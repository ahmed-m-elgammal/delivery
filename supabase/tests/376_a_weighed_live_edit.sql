-- 0376 (to come): an existing item can become a weighed one.
--
-- A supermarket's rice is already on its menu, as a plain item priced per bag.
-- Turning that line into a weighed one is the common case, and today it cannot
-- be done: a live edit goes through apply_live_item_edit (0169), which carries
-- name, category, variants, availability, preparation, options, photo and
-- archive, and nothing about weight. This file is written before the fix.
--
--   * an approved live edit marks the item sold by weight, sets its kilo price
--     and writes its amounts, without touching its variant row;
--   * the amounts are replaced as a set, in the order sent;
--   * switching the item back to a plain one clears the kilo price and removes
--     the amounts;
--   * a weighed edit with no kilo price, no amounts, or an amount that is not
--     whole grams above zero is refused with 22023 and the item is unchanged;
--   * a plain price edit still works exactly as it did.
--
-- Self-contained on the f8374 prefix, rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f8374000-0000-4000-8000-0000000000a1'),
  ('f8374000-0000-4000-8000-0000000000b1');
insert into users (id, auth_provider) values
  ('f8374000-0000-4000-8000-0000000000a1', 'google'),
  ('f8374000-0000-4000-8000-0000000000b1', 'google');
insert into user_roles (user_id, role, status) values
  ('f8374000-0000-4000-8000-0000000000a1', 'admin', 'approved'),
  ('f8374000-0000-4000-8000-0000000000b1', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f8374b00-0000-4000-8000-000000000001', 'supermarket', 'ap368',
   '{"ar": "سوق", "en": "Market"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f8374b00-0000-4000-8000-000000000001', 'f8374000-0000-4000-8000-0000000000b1');

-- rice, already live and already plain
insert into items (id, vendor_id, name, is_available) values
  ('f8374c00-0000-4000-8000-000000000001', 'f8374b00-0000-4000-8000-000000000001',
   '{"ar": "رز", "en": "Rice"}', true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('f8374d00-0000-4000-8000-000000000001', 'f8374c00-0000-4000-8000-000000000001',
   '{}', 5000, true);

create or replace function t_374_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate;
end $f$;
grant execute on function t_374_err(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub": "f8374000-0000-4000-8000-0000000000a1"}', false);

-- ---------------------------------------------------------------------------
-- 1. the plain rice line becomes a weighed one
-- ---------------------------------------------------------------------------
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000001', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500,
     "weight_options": [{"grams": 250}, {"grams": 500}, {"grams": 1000}]}',
   'f8374000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000001');

select t_assert(
  (select sold_by_weight from items where id = 'f8374c00-0000-4000-8000-000000000001'),
  'an approved live edit marks the item sold by weight');

select t_assert(
  (select price_per_kg from items where id = 'f8374c00-0000-4000-8000-000000000001') = 4500,
  'and keeps the kilo price');

select t_assert(
  (select array_agg(grams order by sort_order) from weight_options
    where item_id = 'f8374c00-0000-4000-8000-000000000001') = array[250, 500, 1000],
  'and writes the amounts in the order they were sent');

select t_assert(
  (select price from item_variants where id = 'f8374d00-0000-4000-8000-000000000001') = 5000,
  'and does not touch the variant row the item already had');

-- the dashboard's own read shows what the item is now, so the sheet opens on
-- the kilo price and the amounts instead of a blank form (0377)
select t_assert(
  (select sold_by_weight from vendor_menu_page('f8374b00-0000-4000-8000-000000000001')
    where id = 'f8374c00-0000-4000-8000-000000000001'),
  'the menu page says the item is sold by weight');

select t_assert(
  (select price_per_kg from vendor_menu_page('f8374b00-0000-4000-8000-000000000001')
    where id = 'f8374c00-0000-4000-8000-000000000001') = 4500,
  'and carries its kilo price');

select t_assert(
  (select weight_options from vendor_menu_page('f8374b00-0000-4000-8000-000000000001')
    where id = 'f8374c00-0000-4000-8000-000000000001')
    = '[{"grams": 250}, {"grams": 500}, {"grams": 1000}]'::jsonb,
  'and its amounts in the order the vendor set them');

-- it can be sold now, through the same resolver the quote uses
select t_assert(
  (price_item_line('f8374d00-0000-4000-8000-000000000001', '{}'::uuid[], 1,
     (select id from weight_options
       where item_id = 'f8374c00-0000-4000-8000-000000000001' and grams = 500)
   ) ->> 'unit_price')::bigint = 2250,
  'and 500 g of it prices at 2250');

-- ---------------------------------------------------------------------------
-- 2. the amounts are replaced as a set
-- ---------------------------------------------------------------------------
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000002', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4600,
     "weight_options": [{"grams": 1000}]}',
   'f8374000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000002');

select t_assert(
  (select array_agg(grams order by sort_order) from weight_options
    where item_id = 'f8374c00-0000-4000-8000-000000000001') = array[1000],
  'the amounts are replaced, not added to');

-- ---------------------------------------------------------------------------
-- 2b. the same amounts in a different order keep their ids
--
-- A cart names an amount by its id. Replacing the set on every save gave the
-- same 500 g a new id, and every cart holding the old one was refused with "not
-- an amount this shop sells" - a reorder by the shop emptying carts (A7).
-- ---------------------------------------------------------------------------
reset role;
create temp table ids_before as
  select grams, id from weight_options
   where item_id = 'f8374c00-0000-4000-8000-000000000001';
grant select on ids_before to authenticated;

insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000012', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "weight_options": [{"grams": 1000}, {"grams": 500}, {"grams": 250}]}',
   'f8374000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000012');

select t_assert(
  not exists (
    select 1 from weight_options w
      join ids_before b on b.grams = w.grams
     where w.item_id = 'f8374c00-0000-4000-8000-000000000001'
       and w.id <> b.id),
  'an amount the shop still sells keeps its id through a reorder');

select t_assert(
  (select array_agg(grams order by sort_order) from weight_options
    where item_id = 'f8374c00-0000-4000-8000-000000000001') = array[1000, 500, 250],
  'and the new order is the one the vendor sent');

reset role;
drop table ids_before;
set role authenticated;

-- ---------------------------------------------------------------------------
-- 3. back to a plain item
-- ---------------------------------------------------------------------------
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000003', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": false}',
   'f8374000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000003');

select t_assert(
  not (select sold_by_weight from items where id = 'f8374c00-0000-4000-8000-000000000001'),
  'an item can be switched back to a plain one');

select t_assert(
  (select price_per_kg from items where id = 'f8374c00-0000-4000-8000-000000000001') is null,
  'and its kilo price goes with the flag');

select t_assert(
  (select count(*) from weight_options
    where item_id = 'f8374c00-0000-4000-8000-000000000001') = 0,
  'and its amounts are removed');

-- ---------------------------------------------------------------------------
-- 4. an edit that cannot be sold is refused, and changes nothing
-- ---------------------------------------------------------------------------
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000004', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "weight_options": [{"grams": 500}]}',
   'f8374000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000004')$q$) = '22023',
  'a weighed edit with no kilo price is refused');

select t_assert(
  not (select sold_by_weight from items where id = 'f8374c00-0000-4000-8000-000000000001'),
  'and the item is unchanged');

select t_assert(
  (select status from item_edits where id = 'f8374e00-0000-4000-8000-000000000004') = 'pending',
  'and the edit stays pending for the vendor to fix');

reset role;
delete from item_edits where id = 'f8374e00-0000-4000-8000-000000000004';

reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000005', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500}',
   'f8374000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000005')$q$) = '22023',
  'a weighed edit with no amounts is refused');

reset role;
delete from item_edits where id = 'f8374e00-0000-4000-8000-000000000005';

reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000006', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500, "weight_options": [{"grams": 0}]}',
   'f8374000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000006')$q$) = '22023',
  'an amount of zero grams is refused');

reset role;
delete from item_edits where id = 'f8374e00-0000-4000-8000-000000000006';

reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000007', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500, "weight_options": [{"grams": 500}],
     "option_groups": [{"name": {"en": "Extras", "ar": "إضافات"}, "kind": "extra",
                        "min_select": 0, "max_select": 1,
                        "options": [{"name": {"en": "Cheese", "ar": "جبنة"}, "price": 500}]}]}',
   'f8374000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000007')$q$) = '22023',
  'a weighed edit that carries choices is refused, the live-edit half of A3');

select t_assert(
  (select count(*) from item_option_groups
    where item_id = 'f8374c00-0000-4000-8000-000000000001') = 0,
  'and the choices are not written either');

select t_assert(
  not (select sold_by_weight from items where id = 'f8374c00-0000-4000-8000-000000000001'),
  'and the item is still plain');

reset role;
delete from item_edits where id = 'f8374e00-0000-4000-8000-000000000007';

-- an item that already carries choices cannot be turned weighed either: the
-- edit sends only weight keys, so the guard has to look at the item, not at
-- the proposal (reviewer's note on 0376's exists arm)
reset role;
insert into option_groups (id, vendor_id, name, kind) values
  ('f8374f00-0000-4000-8000-000000000001', 'f8374b00-0000-4000-8000-000000000001',
   '{"ar": "إضافات", "en": "Extras"}', 'extra');
insert into item_option_groups (item_id, group_id) values
  ('f8374c00-0000-4000-8000-000000000001', 'f8374f00-0000-4000-8000-000000000001');
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000008', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500, "weight_options": [{"grams": 500}]}',
   'f8374000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000008')$q$) = '22023',
  'an item that already has choices cannot be turned weighed');

select t_assert(
  not (select sold_by_weight from items where id = 'f8374c00-0000-4000-8000-000000000001'),
  'and it is still a plain item');

reset role;
delete from item_edits where id = 'f8374e00-0000-4000-8000-000000000008';
delete from item_option_groups where group_id = 'f8374f00-0000-4000-8000-000000000001';
delete from option_groups where id = 'f8374f00-0000-4000-8000-000000000001';

-- the third door (QA): an item that is ALREADY sold by the kilo, and a live
-- edit that adds a priced option group. Nothing about the weight changes, so
-- a guard that only looks at weight keys never runs - and the shop ends up
-- with extras the resolver will not charge.
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000009', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500, "weight_options": [{"grams": 500}]}',
   'f8374000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000009');
reset role;
select t_assert(
  (select sold_by_weight from items where id = 'f8374c00-0000-4000-8000-000000000001'),
  'the item is weighed before the next edit');

insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000010', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"option_groups": [{"name": {"en": "Extras", "ar": "إضافات"}, "kind": "extra",
                        "min_select": 0, "max_select": 1,
                        "options": [{"name": {"en": "Bag", "ar": "شنطة"}, "price": 500}]}]}',
   'f8374000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000010')$q$) = '22023',
  'a weighed item cannot be given choices by a live edit either');

select t_assert(
  (select count(*) from item_option_groups
    where item_id = 'f8374c00-0000-4000-8000-000000000001') = 0,
  'and no choices are written');

reset role;
delete from item_edits where id in ('f8374e00-0000-4000-8000-000000000009',
                                    'f8374e00-0000-4000-8000-000000000010');

-- ---------------------------------------------------------------------------
-- 5. a plain price edit still works exactly as it did
-- ---------------------------------------------------------------------------
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8374e00-0000-4000-8000-000000000007', 'f8374b00-0000-4000-8000-000000000001',
   'f8374c00-0000-4000-8000-000000000001',
   '{"variants": [{"id": "f8374d00-0000-4000-8000-000000000001", "price": 6000}]}',
   'f8374000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8374e00-0000-4000-8000-000000000007');

select t_assert(
  (select price from item_variants where id = 'f8374d00-0000-4000-8000-000000000001') = 6000,
  'a plain price edit is unchanged');

rollback;
