-- 0328: what a vendor's add reads, and the refusal a retired product gets.
--
-- What this file holds shut:
--   1. the read answers the fields the copy uses - both names, the photo key,
--      the price hint and the primary shelf - and nothing it does not;
--   2. a code typed in lower case finds its product, because the code is the
--      file's own and its shape is fixed;
--   3. a product the import has switched off is refused by name, which is the
--      guard against a stale screen adding something we withdrew;
--   4. a code that is not in the library, and an empty one, are refused;
--   5. a customer and a guest cannot read it at all.
--
-- Rolls back. Ids use the fe328 prefix.

create or replace function t_0328_err(p_sql text) returns text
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
values ('cheese_328', '{"ar": "أجبان", "en": "Cheese"}', 1);
insert into library_products (code, name, photo_key, price_hint, source_shops) values
  ('LIB-328001', '{"ar": "جبنة بيضاء", "en": "White cheese"}',
   'library/fe328000-0000-4000-8000-000000000001/fe328000-0000-4000-8000-0000000000a1.webp',
   32000, 3),
  ('LIB-328002', '{"ar": "جبنة قديمة", "en": null}', null, 25000, 1);
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true from library_products p, library_sections s
 where p.code in ('LIB-328001', 'LIB-328002') and s.code = 'cheese_328';

insert into auth.users (id) values ('fe328000-0000-4000-8000-0000000000f1'),
                                   ('fe328000-0000-4000-8000-0000000000f2');
insert into users (id, auth_provider) values
  ('fe328000-0000-4000-8000-0000000000f1', 'google'),
  ('fe328000-0000-4000-8000-0000000000f2', 'google');
insert into vendors (id, type_code, slug, name, status)
values ('fe328000-0000-4000-8000-0000000000e1', 'restaurant', 'lib-copy', '{"en": "V"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role)
values ('fe328000-0000-4000-8000-0000000000e1', 'fe328000-0000-4000-8000-0000000000f1', 'owner');
grant select on all tables in schema public to authenticated;

-- 1. the read ----------------------------------------------------------------

select t_as_authenticated('fe328000-0000-4000-8000-0000000000f1');
select t_assert((select name ->> 'ar' from library_copy_source('LIB-328001')) = 'جبنة بيضاء',
  'the vendor reads the Arabic name the copy will carry');
select t_assert((select name ->> 'en' from library_copy_source('LIB-328001')) = 'White cheese',
  'and the English one');
select t_assert((select photo_key from library_copy_source('LIB-328001'))
                = 'library/fe328000-0000-4000-8000-000000000001/fe328000-0000-4000-8000-0000000000a1.webp',
  'and the photo key');
select t_assert((select price_hint from library_copy_source('LIB-328001')) = 32000,
  'and the price hint');
select t_assert((select section_name ->> 'en' from library_copy_source('LIB-328001')) = 'Cheese',
  'and the shelf it goes into');

-- 2. the code is the file's own, so its case is not the vendor's problem ------

select t_assert((select code from library_copy_source('  lib-328001 ')) = 'LIB-328001',
  'a code typed with spaces and lower case finds its product');

-- 3. a retired product is refused -------------------------------------------

reset role;
update library_products set is_active = false where code = 'LIB-328002';
select t_as_authenticated('fe328000-0000-4000-8000-0000000000f1');
select t_assert(t_0328_err($q$select * from library_copy_source('LIB-328002')$q$)
                like '%library_copy:product_retired:LIB-328002%',
  'a retired product cannot be copied into a menu');

-- 4. what is not there --------------------------------------------------------

select t_assert(t_0328_err($q$select * from library_copy_source('LIB-328999')$q$)
                like '%library_copy:unknown_product:LIB-328999%',
  'a code that is not in the library is refused by name');
select t_assert(t_0328_err($q$select * from library_copy_source('   ')$q$)
                like '%library_copy:code_required%',
  'an empty code is refused');

-- 5. a customer, and a guest --------------------------------------------------

select t_as_authenticated('fe328000-0000-4000-8000-0000000000f2');
select t_assert(t_0328_err($q$select * from library_copy_source('LIB-328001')$q$) like '42501:%',
  'a customer cannot read a library product through the copy');
reset role;
select t_as_anon();
select t_assert(t_0328_err($q$select * from library_copy_source('LIB-328001')$q$) like '42501:%',
  'a guest cannot read it either');

reset role;
rollback;
