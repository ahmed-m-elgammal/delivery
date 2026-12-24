-- 0326: a library photo is a stored photo, and no menu key got any looser.
--
-- What this file holds shut:
--   1. a library key is a stored photo key, and so is a menu key;
--   2. a library key is valid for every vendor, because the picture is ours;
--   3. another vendor's menu key is still refused, which is what the widening
--      must not have cost;
--   4. nothing outside the two shapes is accepted: no traversal, no other
--      prefix, no other extension, no bare string;
--   5. the library's own column refuses a key that is not a library key, and a
--      product with no photo is still legal.
--
-- Rolls back. Ids use the fe326 prefix.

create or replace function t_0326_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

reset role;
begin;

-- 1. the two shapes ----------------------------------------------------------

select t_assert(menu_photo_key_ok('menus/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.jpg'),
  'a menu key is still a stored photo key');
select t_assert(menu_photo_key_ok('library/fe326000-0000-4000-8000-000000000001/fe326000-0000-4000-8000-0000000000a1.webp'),
  'a library key is a stored photo key');
select t_assert(library_photo_key_ok('library/fe326000-0000-4000-8000-000000000001/fe326000-0000-4000-8000-0000000000a1.webp'),
  'the library check accepts the library shape');
select t_assert(menu_photo_key_ok(null), 'no photo at all is legal');

-- 2. valid for every vendor, and 3. still not for another vendor's menu -------

select t_assert(menu_photo_key_of_vendor(
         'library/fe326000-0000-4000-8000-000000000001/fe326000-0000-4000-8000-0000000000a1.webp',
         'fe326000-0000-4000-8000-0000000000e1'),
  'a library key is valid for one vendor');
select t_assert(menu_photo_key_of_vendor(
         'library/fe326000-0000-4000-8000-000000000001/fe326000-0000-4000-8000-0000000000a1.webp',
         'fe326000-0000-4000-8000-0000000000e2'),
  'and for every other vendor too: the photo is ours, not a shop''s');

select t_assert(menu_photo_key_of_vendor(
         'menus/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.jpg',
         'fe326000-0000-4000-8000-0000000000e1'),
  'a vendor may still attach their own menu photo');
select t_assert(not menu_photo_key_of_vendor(
         'menus/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.jpg',
         'fe326000-0000-4000-8000-0000000000e2'),
  'another vendor''s menu photo is still refused');

-- 4. nothing outside the two shapes -----------------------------------------

select t_assert(not menu_photo_key_ok('../../etc/passwd'), 'a path is not a photo key');
select t_assert(not menu_photo_key_ok('library/../fe326000-0000-4000-8000-000000000001/x.webp'),
  'a traversal is not a library key');
select t_assert(not menu_photo_key_ok('library/fe326000-0000-4000-8000-000000000001/x.webp'),
  'a library key needs a photo id, not a name');
select t_assert(not menu_photo_key_ok('library/fe326000-0000-4000-8000-000000000001/fe326000-0000-4000-8000-0000000000a1.png'),
  'a library photo is a webp, and a png under library/ is not a library key');
select t_assert(not menu_photo_key_ok('brands/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.jpg'),
  'a brand key is still not a menu photo, exactly as before');
select t_assert(menu_photo_key_ok('menus/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.webp'),
  'a menu photo is jpg, png or webp, and webp was already accepted');
select t_assert(not menu_photo_key_ok('menus/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.gif'),
  'an extension the gateway never writes is not a photo key');

-- 5. the library's own column -------------------------------------------------

insert into library_sections (code, name, sort_order)
values ('cheese_326', '{"ar": "أجبان", "en": "Cheese"}', 1);

select t_assert(t_0326_err($q$
  insert into library_products (code, name, photo_key)
  values ('LIB-326001', '{"ar": "جبنة"}', 'menus/fe326000-0000-4000-8000-0000000000e1/fe326000-0000-4000-8000-0000000000a1.jpg')$q$)
  like '23514:%',
  'a menu key cannot be stored as a library photo');

select t_assert(t_0326_err($q$
  insert into library_products (code, name, photo_key)
  values ('LIB-326001', '{"ar": "جبنة"}', 'library/not-a-uuid/also-not.webp')$q$)
  like '23514:%',
  'a library photo key that is not the shape is refused');

-- a product with no photo is legal: the screen draws the placeholder
insert into library_products (code, name, photo_key)
values ('LIB-326002', '{"ar": "جبنة بلا صورة"}', null);
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true from library_products p, library_sections s
 where p.code = 'LIB-326002' and s.code = 'cheese_326';
select t_assert((select photo_key from library_products where code = 'LIB-326002') is null,
  'a product with no photo is written');

reset role;
rollback;
