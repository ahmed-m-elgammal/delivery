-- 0373 (to come): an approved weighed item keeps its weight.
--
-- The vendor half of the by-weight defect. A supermarket that marks an item
-- sold by the kilo and sends its price per kilo and its amounts (125 g, 500 g,
-- 1 kg) to the approval queue gets, today, an item with none of it: the
-- approve path writes name, availability, photo and variants, and drops
-- sold_by_weight, price_per_kg and the amounts. The vendor believes it worked,
-- the customer sees a plain item priced at zero, and nobody is told.
--
-- This file is written before the fix and fails on it:
--   * an approved weighed item is sold_by_weight, carries its kilo price, has
--     its amounts in the vendor's order, and still has the variant row a line
--     points at;
--   * a weighed proposal with no price per kilo, or with no amounts, is refused
--     at approval rather than going live unsellable;
--   * a plain proposal is unchanged: no kilo price, no amounts, no flag.
--
-- Self-contained on the f8373 prefix, rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f8373000-0000-4000-8000-0000000000a1'),
  ('f8373000-0000-4000-8000-0000000000b1');
insert into users (id, auth_provider) values
  ('f8373000-0000-4000-8000-0000000000a1', 'google'),
  ('f8373000-0000-4000-8000-0000000000b1', 'google');
insert into user_roles (user_id, role, status) values
  ('f8373000-0000-4000-8000-0000000000a1', 'admin', 'approved'),
  ('f8373000-0000-4000-8000-0000000000b1', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f8373b00-0000-4000-8000-000000000001', 'supermarket', 'ap367',
   '{"ar": "سوق", "en": "Market"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f8373b00-0000-4000-8000-000000000001', 'f8373000-0000-4000-8000-0000000000b1');

-- what the dashboard sends for a weighed item: the flag, the kilo price and the
-- amounts, with the variant row every item carries
insert into item_edits (id, vendor_id, proposed, submitted_by) values
  ('f8373e00-0000-4000-8000-000000000001', 'f8373b00-0000-4000-8000-000000000001',
   '{"name": {"ar": "رز", "en": "Rice"}, "category": {"ar": "حبوب", "en": "Grains"},
     "is_available": true,
     "sold_by_weight": true, "price_per_kg": 4500,
     "weight_options": [{"grams": 250}, {"grams": 500}, {"grams": 1000}],
     "variants": [{"label": null, "price": 0, "is_available": true}]}',
   'f8373000-0000-4000-8000-0000000000b1'),
  -- a weighed item with no kilo price cannot be sold, so it cannot go live
  ('f8373e00-0000-4000-8000-000000000002', 'f8373b00-0000-4000-8000-000000000001',
   '{"name": {"ar": "زيت", "en": "Oil"}, "category": {"ar": "حبوب", "en": "Grains"},
     "sold_by_weight": true,
     "weight_options": [{"grams": 500}],
     "variants": [{"label": null, "price": 0}]}',
   'f8373000-0000-4000-8000-0000000000b1'),
  -- nor can one with no amounts to buy
  ('f8373e00-0000-4000-8000-000000000003', 'f8373b00-0000-4000-8000-000000000001',
   '{"name": {"ar": "ملح", "en": "Salt"}, "category": {"ar": "حبوب", "en": "Grains"},
     "sold_by_weight": true, "price_per_kg": 3000,
     "variants": [{"label": null, "price": 0}]}',
   'f8373000-0000-4000-8000-0000000000b1'),
  -- a plain item keeps behaving exactly as it did
  ('f8373e00-0000-4000-8000-000000000004', 'f8373b00-0000-4000-8000-000000000001',
   '{"name": {"ar": "شاي", "en": "Tea"}, "category": {"ar": "حبوب", "en": "Grains"},
     "variants": [{"label": null, "price": 10000}]}',
   'f8373000-0000-4000-8000-0000000000b1');

create or replace function t_373_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;
grant execute on function t_373_err(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub": "f8373000-0000-4000-8000-0000000000a1"}', false);

create temp table made373 (name text, id uuid);
grant all on made373 to authenticated;
insert into made373 values ('rice', approve_item_edit('f8373e00-0000-4000-8000-000000000001'));
insert into made373 values ('tea', approve_item_edit('f8373e00-0000-4000-8000-000000000004'));

-- the weighed item keeps its weight
select t_assert(
  (select sold_by_weight from items where id = (select id from made373 where name = 'rice')),
  'an approved weighed item is still sold by weight');

select t_assert(
  (select price_per_kg from items where id = (select id from made373 where name = 'rice')) = 4500,
  'and keeps the price per kilo the vendor set');

select t_assert(
  (select array_agg(grams order by sort_order) from weight_options
    where item_id = (select id from made373 where name = 'rice')) = array[250, 500, 1000],
  'and the amounts it is sold in, in the vendor order');

select t_assert(
  (select count(*) from item_variants where item_id = (select id from made373 where name = 'rice')) = 1,
  'and the variant row a line points at');

-- a plain item is untouched
select t_assert(
  not (select sold_by_weight from items where id = (select id from made373 where name = 'tea')),
  'a plain item is not sold by weight');

select t_assert(
  (select price_per_kg from items where id = (select id from made373 where name = 'tea')) is null,
  'and carries no kilo price');

select t_assert(
  (select count(*) from weight_options where item_id = (select id from made373 where name = 'tea')) = 0,
  'and no amounts');

-- a flag that is not a boolean is refused as a bad proposal, not as a cast
-- error: 1 is not true, and 22P02 is not a code the dashboard can explain (A6)
reset role;
insert into item_edits (id, vendor_id, proposed, submitted_by) values
  ('f8373e00-0000-4000-8000-000000000010', 'f8373b00-0000-4000-8000-000000000001',
   '{"name": {"ar": "سكر", "en": "Sugar"}, "category": {"ar": "حبوب", "en": "Grains"},
     "sold_by_weight": 1, "price_per_kg": 3000,
     "weight_options": [{"grams": 500}], "variants": [{"label": null, "price": 0}]}',
   'f8373000-0000-4000-8000-0000000000b1');
set role authenticated;
select t_assert(
  t_373_err($q$select approve_item_edit('f8373e00-0000-4000-8000-000000000010')$q$) like '22023:%',
  'a flag that is not true or false is a bad proposal, not a raw cast error');
reset role;
delete from item_edits where id = 'f8373e00-0000-4000-8000-000000000010';
set role authenticated;

-- a weighed item cannot carry priced choices: the resolver ignores what they
-- add, so the shop would give them away (A3)
reset role;
insert into item_edits (id, vendor_id, proposed, submitted_by) values
  ('f8373e00-0000-4000-8000-000000000011', 'f8373b00-0000-4000-8000-000000000001',
   '{"name": {"ar": "مكسرات", "en": "Nuts"}, "category": {"ar": "حبوب", "en": "Grains"},
     "sold_by_weight": true, "price_per_kg": 9000,
     "weight_options": [{"grams": 500}],
     "option_groups": [{"name": {"en": "Packaging"}, "kind": "extra", "min_select": 0,
                        "max_select": 1,
                        "options": [{"name": {"en": "Gift box"}, "price": 2000}]}],
     "variants": [{"label": null, "price": 0}]}',
   'f8373000-0000-4000-8000-0000000000b1');
set role authenticated;
select t_assert(
  t_373_err($q$select approve_item_edit('f8373e00-0000-4000-8000-000000000011')$q$) like '22023:%',
  'a weighed item with priced choices is refused, because the choices would be free');
reset role;
delete from item_edits where id = 'f8373e00-0000-4000-8000-000000000011';
set role authenticated;

-- an item that cannot be sold is refused at approval, and stays pending
select t_assert(
  t_373_err($q$select approve_item_edit('f8373e00-0000-4000-8000-000000000002')$q$) like '22023:%',
  'a weighed item with no kilo price is refused, and says so');

select t_assert(
  (select status from item_edits where id = 'f8373e00-0000-4000-8000-000000000002') = 'pending',
  'the refused proposal is still pending, so the vendor can fix it');

select t_assert(
  t_373_err($q$select approve_item_edit('f8373e00-0000-4000-8000-000000000003')$q$) like '22023:%',
  'a weighed item with no amounts is refused, and says so');

-- and the item the approval did create can be priced by the server that sells it
select t_assert(
  (price_item_line(
     (select id from item_variants where item_id = (select id from made373 where name = 'rice')),
     '{}'::uuid[], 1,
     (select id from weight_options
       where item_id = (select id from made373 where name = 'rice') and grams = 500)
   ) ->> 'unit_price')::bigint = 2250,
  'an item made through approval prices 500 g at 2250, the same number as the quote');

rollback;
