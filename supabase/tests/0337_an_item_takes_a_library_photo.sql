-- 0337: an item that already exists takes its picture from the library, and
-- keeps its own name and price.
--
-- What this file holds shut:
--   1. a vendor points its own item at a library product's photo, and the key is
--      stored as it is - a reference, never a copy;
--   2. the item's name and its prices are exactly what they were: this feature
--      cannot touch them;
--   3. one column holds it, so a picture is either an upload or a library
--      reference and never both - setting one replaces the other;
--   4. a key that is not a library key and not this vendor's own menu key is
--      still refused, so the fence is no wider than the library's shape;
--   5. the library row itself is untouched by any of it.
--
-- Rolls back. Ids use the f337 prefix.

reset role;
begin;

create or replace function t_0337_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

insert into users (id, auth_provider) values
  ('00000337-0000-4000-8000-000000000001', 'email')
on conflict (id) do nothing;

insert into vendors (id, type_code, slug, name, status)
select '00000337-1000-4000-8000-000000000001', (select code from vendor_types limit 1),
       'shop-337-a', '{"ar":"متجر ٣٣٧","en":"Shop 337"}'::jsonb, 'active'
on conflict (id) do nothing;

insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('00000337-1000-4000-8000-000000000001', '00000337-0000-4000-8000-000000000001', 'owner')
on conflict do nothing;

insert into categories (id, vendor_id, name, sort_order) values
  ('00000337-2000-4000-8000-000000000001', '00000337-1000-4000-8000-000000000001',
   '{"ar":"شاي","en":"Tea"}', 1);

insert into items (id, vendor_id, category_id, name, sort_order) values
  ('00000337-3000-4000-8000-000000000001', '00000337-1000-4000-8000-000000000001',
   '00000337-2000-4000-8000-000000000001', '{"ar":"شاي العروسة","en":"El Arousa tea"}', 1);
insert into item_variants (item_id, label, price, sort_order) values
  ('00000337-3000-4000-8000-000000000001', '{"ar":"٢٥٠ جم","en":"250 g"}', 4500, 1);

-- a library product with a photo of its own
insert into library_sections (id, code, name, sort_order) values
  ('00000337-4000-4000-8000-000000000001', 'tea_337', '{"ar":"شاي","en":"Tea"}', 1);
insert into library_products (id, code, name, photo_key) values
  ('00000337-5000-4000-8000-000000000001', 'LIB-900337', '{"ar":"شاي العروسة","en":"El Arousa tea"}',
   'library/00000337-5000-4000-8000-000000000001/00000337-6000-4000-8000-000000000001.webp');

select t_as_authenticated('00000337-0000-4000-8000-000000000001');

-- 1 and 2: the picture is taken, the name and the price are not touched
select t_assert(
  set_item_photo('00000337-3000-4000-8000-000000000001',
                 'library/00000337-5000-4000-8000-000000000001/00000337-6000-4000-8000-000000000001.webp')
  = 'library/00000337-5000-4000-8000-000000000001/00000337-6000-4000-8000-000000000001.webp',
  'a vendor points its own item at a library product''s photo, and the key is stored as it is');

reset role;
select t_assert(
  (select image_key from items where id = '00000337-3000-4000-8000-000000000001')
  = 'library/00000337-5000-4000-8000-000000000001/00000337-6000-4000-8000-000000000001.webp',
  'the item holds a reference to the library key, not a copy of anything');
select t_assert(
  (select name from items where id = '00000337-3000-4000-8000-000000000001') = '{"ar":"شاي العروسة","en":"El Arousa tea"}'::jsonb,
  'the item keeps its own name');
select t_assert(
  (select price from item_variants where item_id = '00000337-3000-4000-8000-000000000001') = 4500,
  'and its own price');

-- 5: the library row is untouched
select t_assert(
  (select photo_key from library_products where id = '00000337-5000-4000-8000-000000000001')
  = 'library/00000337-5000-4000-8000-000000000001/00000337-6000-4000-8000-000000000001.webp',
  'the library row still points at its own photo: nothing was moved or copied out of it');

-- 3: one column, so the two kinds replace each other
select t_as_authenticated('00000337-0000-4000-8000-000000000001');
select set_item_photo('00000337-3000-4000-8000-000000000001',
                      'menus/00000337-1000-4000-8000-000000000001/00000337-7000-4000-8000-000000000001.jpg');
reset role;
select t_assert(
  (select image_key from items where id = '00000337-3000-4000-8000-000000000001')
  = 'menus/00000337-1000-4000-8000-000000000001/00000337-7000-4000-8000-000000000001.jpg',
  'an upload replaces the library reference: an item never holds both');

-- 4: the fence is exactly the library's shape and this vendor's own menu keys
select t_as_authenticated('00000337-0000-4000-8000-000000000001');
select t_assert(t_0337_err($q$select set_item_photo('00000337-3000-4000-8000-000000000001', 'library/not-a-uuid/also-not.webp')$q$)
                like 'P0001:vendor_item_photo:invalid_key%',
  'a library key that is not the library''s shape is refused');
select t_assert(t_0337_err($q$select set_item_photo('00000337-3000-4000-8000-000000000001', 'library/../../etc/passwd')$q$)
                like 'P0001:vendor_item_photo:invalid_key%',
  'and so is a traversal dressed as one');

-- The two that actually reach the uuid cast: the key pattern accepts
-- [0-9a-f-]{36} per segment, which thirty-six dashes and thirty-six letters both
-- satisfy, and casting either raised 22P02 before the shape was checked.
select t_assert(
  t_0337_err($q$select set_item_photo('00000337-3000-4000-8000-000000000001',
    'menus/------------------------------------/------------------------------------.webp')$q$)
  like 'P0001:vendor_item_photo:invalid_key%',
  'a menu key of thirty-six dashes is refused as an invalid key, not as 22P02');
select t_assert(
  t_0337_err($q$select set_item_photo('00000337-3000-4000-8000-000000000001',
    'menus/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.webp')$q$)
  like 'P0001:vendor_item_photo:invalid_key%',
  'and so is one of thirty-six letters');
select t_assert(
  t_0337_err($q$select set_item_photo('00000337-3000-4000-8000-000000000001',
    'menus/00000337-1000-4000-8000-00000000000/00000337-7000-4000-8000-000000000001.jpg')$q$)
  like 'P0001:vendor_item_photo:invalid_key%',
  'and a segment one character short of a uuid');

rollback;
