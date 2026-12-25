-- 0329: what the library screen reads.
--
-- What this file holds shut:
--   1. a search in Arabic finds a product whose name is spelled with a ta
--      marbuta, when the shopkeeper typed a ha - the fold is the database's,
--      and the screen never repeats it;
--   2. an English search finds the English name, and never a product that has
--      none;
--   3. a shelf shows the products on it, including one whose primary shelf is a
--      different one;
--   4. a page stays at 24 however many the screen asks for, and the next page
--      carries on from the last row without repeating it;
--   5. a retired product is not in the list, because a vendor cannot add what
--      the library has withdrawn;
--   6. a customer and a guest are refused, so the list is a vendor's and an
--      admin's;
--   7. the search is a prefix, and a % typed into the box is a letter.
--
-- Every count that could meet a real library row is taken on the shelf this
-- file creates, so the file passes on its own and on a database the import has
-- already filled.
--
-- Rolls back. Ids use the fb329 prefix.

create or replace function t_0329_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

reset role;
begin;

insert into library_sections (code, name, sort_order) values
  ('cheese_329', '{"ar": "أجبان", "en": "Cheese"}', 1),
  ('dairy_329', '{"ar": "ألبان", "en": "Dairy"}', 2);

-- 30 products on the cheese shelf, so a page boundary is real, plus the three
-- rows the other assertions need
insert into library_products (code, name, photo_key, price_hint, source_shops)
select 'LIB-329' || lpad(n::text, 3, '0'),
       jsonb_build_object('ar', 'جبنة صنف ' || n, 'en', 'Cheese kind ' || n),
       'library/fb329000-0000-4000-8000-000000000001/'
         || '00000000-0000-4000-8000-' || lpad(n::text, 12, '0') || '.webp',
       30000, 2
  from generate_series(1, 30) as n;
insert into library_products (code, name, price_hint, source_shops) values
  ('LIB-329900', '{"ar": "لبن رايب", "en": "Rayeb milk"}', 12000, 4),
  ('LIB-329901', '{"ar": "جبنة قديمة", "en": null}', 25000, 1),
  ('LIB-329902', '{"ar": "زبدة بلدي 100%", "en": "Country butter"}', 40000, 2);

insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true
  from library_products p, library_sections s
 where p.code like 'LIB-329%' and p.code <> 'LIB-329900' and s.code = 'cheese_329';

-- the milk sits on dairy, and is also on the cheese shelf without being primary
-- there: a shelf list is a membership, not the primary row alone
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true from library_products p, library_sections s
 where p.code = 'LIB-329900' and s.code = 'dairy_329';
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, false from library_products p, library_sections s
 where p.code = 'LIB-329900' and s.code = 'cheese_329';

insert into auth.users (id) values ('fb329000-0000-4000-8000-0000000000f1'),
                                   ('fb329000-0000-4000-8000-0000000000f2');
insert into users (id, auth_provider) values
  ('fb329000-0000-4000-8000-0000000000f1', 'google'),
  ('fb329000-0000-4000-8000-0000000000f2', 'google');
insert into vendors (id, type_code, slug, name, status)
values ('fb329000-0000-4000-8000-0000000000e1', 'market', 'lib-browse', '{"en": "V"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role)
values ('fb329000-0000-4000-8000-0000000000e1', 'fb329000-0000-4000-8000-0000000000f1', 'owner');

-- 1. Arabic, folded -----------------------------------------------------------

select t_as_authenticated('fb329000-0000-4000-8000-0000000000f1');
select t_assert((select count(*) from library_browse('جبنه قديمه') where code = 'LIB-329901') = 1,
  'two ha spellings find a name written with two ta marbutas');
select t_assert((select count(*) from library_browse('  جبنة قديمة  ') where code = 'LIB-329901') = 1,
  'and the spaces a phone adds around a name are not part of it');

-- 2. English, on its own key --------------------------------------------------

select t_assert((select count(*) from library_browse('cheese kind 1') where code like 'LIB-329%') = 11,
  'an English prefix finds the English name');
select t_assert((select count(*) from library_browse('milk') where code = 'LIB-329900') = 1,
  'and a word later in the name finds it too, which is what 0330 added');
select t_assert((select count(*) from library_browse('rayeb') where code = 'LIB-329900') = 1,
  'a product with an English name is found by the start of that name');
select t_assert((select count(*) from library_browse('rayeb') where code = 'LIB-329901') = 0,
  'and a product with no English name is never found by an English search');
select t_assert((select count(*) from library_browse('ilk') where code like 'LIB-329%') = 0,
  'the middle of a word is not a prefix, so it finds nothing');

-- 3. a shelf is a membership --------------------------------------------------

select t_assert((select count(*) from library_browse(
    'لبن رايب', (select id from library_sections where code = 'cheese_329'))
    where code = 'LIB-329900') = 1,
  'the cheese shelf holds the milk that also sits on it, though dairy is its primary');
select t_assert((select count(*) from library_browse(
    null, (select id from library_sections where code = 'dairy_329'))) = 1,
  'the dairy shelf holds only the milk');
select t_assert((select count(*) from library_browse(
    null, (select id from library_sections where code = 'cheese_329'), null, null, 1000)) = 24,
  'and a screen asking a shelf for a thousand still gets 24');

-- 4. a page stays at 24, and the next one carries on --------------------------

create temp table t_0329_page as
  select * from library_browse(null, (select id from library_sections where code = 'cheese_329'), null, null, 24);
select t_assert((select count(*) from t_0329_page) = 24, 'the first page is 24 rows');
select t_assert((select count(*) from library_browse(
    null,
    (select id from library_sections where code = 'cheese_329'),
    (select sort_key from t_0329_page order by sort_key desc, code desc limit 1),
    (select code from t_0329_page order by sort_key desc, code desc limit 1),
    24)) = 9,
  'and the second page holds the nine the first one did not');
select t_assert(not exists (
    select 1 from library_browse(
      null,
      (select id from library_sections where code = 'cheese_329'),
      (select sort_key from t_0329_page order by sort_key desc, code desc limit 1),
      (select code from t_0329_page order by sort_key desc, code desc limit 1),
      24) b
     where b.code in (select code from t_0329_page)),
  'no row is on both pages');
select t_assert((select count(*) from t_0329_page where section_name ->> 'en' <> 'Cheese') = 0,
  'every row carries the shelf it is filed under');

-- 5. a retired product is not browsable --------------------------------------

reset role;
update library_products set is_active = false where code = 'LIB-329901';
select t_as_authenticated('fb329000-0000-4000-8000-0000000000f1');
select t_assert((select count(*) from library_browse('جبنة قديمة')
                  where code like 'LIB-329%') = 0,
  'a product the import switched off is not in the list');
select t_assert(not exists (select 1 from library_browse(
    null, (select id from library_sections where code = 'cheese_329'))
    where code = 'LIB-329901'),
  'and the shelf it sat on no longer holds it');

-- 6. any word in a name finds it, and % is a letter --------------------------
-- 0330 made the middle word a hit: the search reads the words table, not the
-- start of the name

select t_assert((select count(*) from library_browse('بلدي') where code = 'LIB-329902') = 1,
  'a word in the middle of a name finds its product');
select t_assert((select count(*) from library_browse('رومي') where code like 'LIB-329%') = 0,
  'and a word that is in no name finds nothing');
select t_assert((select count(*) from library_browse('%') where code like 'LIB-329%') = 0,
  'a % typed into the box is a letter and not a wildcard');
select t_assert((select count(*) from library_browse('زبدة بلدي 100%') where code = 'LIB-329902') = 1,
  'and a name that really holds one is still found');

-- 7. a customer, and a guest --------------------------------------------------

select t_as_authenticated('fb329000-0000-4000-8000-0000000000f2');
select t_assert(t_0329_err($q$select * from library_browse('جبنة')$q$) like '42501:%',
  'a customer cannot browse the library');
reset role;
select t_as_anon();
select t_assert(t_0329_err($q$select * from library_browse('جبنة')$q$) like '42501:%',
  'a guest cannot browse it either');

reset role;
rollback;
