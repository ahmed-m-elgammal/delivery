-- 0331: a library product goes into a shop's menu as a proposal.
--
-- What this file holds shut:
--   1. the row the add writes is a pending proposal with no item, and it
--      carries the library's name, the library's shelf, the library's picture
--      and the price the shop typed - and nothing the shop could have chosen;
--   2. the same product a second time is refused as already pending;
--   3. a price that is not whole piasters zero or more is refused;
--   4. a code that is not in the library, and a product the import switched
--      off, are refused by name;
--   5. a customer, and staff of another shop, cannot add to this shop;
--   6. an admin approving the proposal produces a real item that keeps the
--      library's name and picture - the whole chain, not just the row.
--
-- Rolls back. Ids use the fb331 prefix.

create or replace function t_0331_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

reset role;
begin;

insert into library_sections (code, name, sort_order)
values ('cheese_331', '{"ar": "أجبان", "en": "Cheese"}', 1);
insert into library_products (code, name, photo_key, price_hint, source_shops) values
  ('LIB-331001', '{"ar": "جبنة رومي قديمة", "en": "Aged romi cheese"}',
   'library/fb331000-0000-4000-8000-000000000001/fb331000-0000-4000-8000-0000000000a1.webp',
   32000, 3),
  ('LIB-331002', '{"ar": "جبنة بيضاء", "en": null}', null, 25000, 1);
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true from library_products p, library_sections s
 where p.code in ('LIB-331001', 'LIB-331002') and s.code = 'cheese_331';

insert into auth.users (id) values
  ('fb331000-0000-4000-8000-0000000000f1'),
  ('fb331000-0000-4000-8000-0000000000f2'),
  ('fb331000-0000-4000-8000-0000000000f3'),
  ('fb331000-0000-4000-8000-0000000000f4');
insert into users (id, auth_provider) values
  ('fb331000-0000-4000-8000-0000000000f1', 'google'),
  ('fb331000-0000-4000-8000-0000000000f2', 'google'),
  ('fb331000-0000-4000-8000-0000000000f3', 'google'),
  ('fb331000-0000-4000-8000-0000000000f4', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('fb331000-0000-4000-8000-0000000000e1', 'market', 'lib-add', '{"en": "V"}', 'active'),
  ('fb331000-0000-4000-8000-0000000000e2', 'market', 'lib-add-other', '{"en": "W"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb331000-0000-4000-8000-0000000000e1', 'fb331000-0000-4000-8000-0000000000f1', 'owner'),
  ('fb331000-0000-4000-8000-0000000000e2', 'fb331000-0000-4000-8000-0000000000f3', 'owner');
insert into user_roles (user_id, role, status) values
  ('fb331000-0000-4000-8000-0000000000f4', 'admin', 'approved');

-- 1. the row the add writes --------------------------------------------------

select t_as_authenticated('fb331000-0000-4000-8000-0000000000f1');
create temp table t_0331_add as
  select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'lib-331001', 4500) as edit_id;

reset role;
select t_assert((select status from item_edits where id = (select edit_id from t_0331_add)) = 'pending',
  'the add is a proposal waiting for an admin');
select t_assert((select item_id from item_edits where id = (select edit_id from t_0331_add)) is null,
  'and it names no item, because the item does not exist yet');
select t_assert((select proposed -> 'name' ->> 'ar' from item_edits where id = (select edit_id from t_0331_add)) = 'جبنة رومي قديمة',
  'the name is the library''s, in Arabic');
select t_assert((select proposed -> 'name' ->> 'en' from item_edits where id = (select edit_id from t_0331_add)) = 'Aged romi cheese',
  'and in English');
select t_assert((select proposed -> 'category' ->> 'en' from item_edits where id = (select edit_id from t_0331_add)) = 'Cheese',
  'the shelf is the library''s');
select t_assert((select proposed -> 'photo_ref' from item_edits where id = (select edit_id from t_0331_add))
                = '"library/fb331000-0000-4000-8000-000000000001/fb331000-0000-4000-8000-0000000000a1.webp"',
  'and so is the picture');
select t_assert((select (proposed -> 'variants' -> 0 ->> 'price')::bigint from item_edits where id = (select edit_id from t_0331_add)) = 4500,
  'the price is the one the shop typed');
select t_assert((select proposed ->> 'library_code' from item_edits where id = (select edit_id from t_0331_add)) = 'LIB-331001',
  'and the row remembers which library product it came from');
select t_assert((select count(*) from items where vendor_id = 'fb331000-0000-4000-8000-0000000000e1') = 0,
  'nothing is live: the shop''s menu is untouched until an admin approves');

-- 2. a second tap -------------------------------------------------------------

select t_as_authenticated('fb331000-0000-4000-8000-0000000000f1');
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331001', 5000)$q$)
                like '%library_add:already_pending:LIB-331001%',
  'the same product twice is already pending');

-- 3. a price the door will not take ------------------------------------------

select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331002', -1)$q$)
                like '%library_add:price_invalid%',
  'a negative price is refused');
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331002', null)$q$)
                like '%library_add:price_invalid%',
  'and so is no price at all');
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', '   ', 4500)$q$)
                like '%library_add:code_required%',
  'and an empty code');

-- 4. a code the library does not have, and one it has withdrawn --------------

select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331999', 4500)$q$)
                like '%library_copy:unknown_product:LIB-331999%',
  'a code that is not in the library is refused by name');
reset role;
update library_products set is_active = false where code = 'LIB-331002';
select t_as_authenticated('fb331000-0000-4000-8000-0000000000f1');
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331002', 4500)$q$)
                like '%library_copy:product_retired:LIB-331002%',
  'and a product we took out of the library cannot be added');

-- 5. who may add to this shop ------------------------------------------------

select t_as_authenticated('fb331000-0000-4000-8000-0000000000f2');
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331001', 4500)$q$)
                like '42501:%',
  'a customer cannot add to a shop');
select t_as_authenticated('fb331000-0000-4000-8000-0000000000f3');
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331001', 4500)$q$)
                like '42501:%',
  'and neither can another shop''s staff, into this shop');
reset role;
select t_as_anon();
select t_assert(t_0331_err($q$select library_add_to_menu('fb331000-0000-4000-8000-0000000000e1', 'LIB-331001', 4500)$q$)
                like '42501:%',
  'and neither can a guest');

-- 6. an admin approving it produces a real item ------------------------------

select t_as_authenticated('fb331000-0000-4000-8000-0000000000f4');
select approve_item_edit((select edit_id from t_0331_add)) as approved_item_id;
select t_assert((select name ->> 'ar' from items where vendor_id = 'fb331000-0000-4000-8000-0000000000e1') = 'جبنة رومي قديمة',
  'the approved item keeps the library''s Arabic name');
select t_assert((select image_key from items where vendor_id = 'fb331000-0000-4000-8000-0000000000e1')
                = 'library/fb331000-0000-4000-8000-000000000001/fb331000-0000-4000-8000-0000000000a1.webp',
  'and the library''s picture');
select t_assert((select price from item_variants v join items i on i.id = v.item_id
                  where i.vendor_id = 'fb331000-0000-4000-8000-0000000000e1') = 4500,
  'and the price the shop typed');
select t_assert((select c.name ->> 'en' from items i join categories c on c.id = i.category_id
                  where i.vendor_id = 'fb331000-0000-4000-8000-0000000000e1') = 'Cheese',
  'in the shelf the library put it on');

reset role;
rollback;
