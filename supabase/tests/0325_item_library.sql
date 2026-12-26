-- 0325: the library's two shapes, and Ali's rule that no product enters
-- without a shelf.
--
-- What this file holds shut:
--   1. a product and its primary shelf can be written in one transaction, in
--      either order, and a product with no primary shelf is refused at commit;
--   2. a product cannot have two primary shelves (the index refuses the second),
--      and demoting the only one is refused at commit too;
--   3. the search key folds the way the repo already folds Arabic: جبنة and
--      جبنه are one key, أ and ا are one letter, and both names are in it;
--   4. a vendor reads the library, a customer and a guest read nothing, and an
--      admin reads it;
--   5. a vendor cannot write it - not an insert, not an update, not a delete -
--      and the import's own functions are not callable from a vendor's session.
--
-- Runs as the authenticated role where the question is a permission. Rolls
-- back. Ids use the fe325 prefix.

-- A refusal helper for this file: the statement either passes (answered 'ok')
-- or answers its sqlstate and message, which is what an assertion can read.
create or replace function t_0325_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

reset role;
begin;

-- One run row exists for the whole file. The log is a log: once a real import
-- has run against the project it has rows, so an assertion that the table is
-- empty only holds on a project nobody has ever used. The permission checks
-- below are proved against a row the test itself writes, which rolls back with
-- the rest of this transaction.
insert into library_import_runs (source_file, sections_written, products_added,
                                 started_at, finished_at)
values ('0325-test-import.csv', 2, 5, now() - interval '1 minute', now());

-- 1. the shapes --------------------------------------------------------------

insert into library_sections (code, name, sort_order) values
  ('cheese_325', '{"ar": "أجبان", "en": "Cheese"}', 1),
  ('detergents_325', '{"ar": "منظفات", "en": "Detergents"}', 2);

select t_assert((select count(*) from library_sections
                  where code in ('cheese_325', 'detergents_325')) = 2,
  'two shelves are written');

-- a shelf needs both names: rule 2 forbids a user-visible string in one
select t_assert(t_0325_err($q$insert into library_sections (code, name)
                             values ('ar_only', '{"ar": "بلا إنجليزي"}')$q$)
                like '23514:%',
  'a shelf with no English name is refused');

-- the code is what a rename never touches, so it has one shape
select t_assert(t_0325_err($q$insert into library_sections (code, name)
                             values ('Cheese 2', '{"ar": "أ", "en": "B"}')$q$)
                like '23514:%',
  'a shelf code that is not a stable slug is refused');

-- 2. a product and its shelf, in either order --------------------------------

insert into library_products (code, name, price_hint, source_shops, photo_key) values
  ('LIB-325001', '{"ar": "جبنة بيضاء", "en": "White cheese"}', 32000, 3,
   'library/fe325000-0000-4000-8000-000000000001/fe325000-0000-4000-8000-0000000000a1.webp');
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true
  from library_products p, library_sections s
 where p.code = 'LIB-325001' and s.code = 'cheese_325';
select t_assert((select count(*) from library_products where code = 'LIB-325001') = 1,
  'a product with its shelf is written');

-- the rule is deferred, so a product row on its own is written at once and
-- refused only at commit: that is what lets the product and its shelf row be
-- written in one transaction, and it is what the next block proves.
insert into library_products (code, name) values ('LIB-325002', '{"ar": "منظف أرضيات"}');
select t_assert((select count(*) from library_products where code = 'LIB-325002') = 1,
  'a product row on its own is written without an immediate refusal');
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true
  from library_products p, library_sections s
 where p.code = 'LIB-325002' and s.code = 'detergents_325';
select t_assert((select count(*) from library_product_sections m
                   join library_products p on p.id = m.product_id
                  where p.code = 'LIB-325002' and m.is_primary) = 1,
  'its shelf row completes the pair');

-- 3. the rule itself, at commit ----------------------------------------------

do $t$
declare
  v_msg text;
begin
  begin
    insert into library_products (code, name) values ('LIB-925001', '{"ar": "بلا رف"}');
    -- the deferred triggers fire here, which is where a commit would fire them
    set constraints all immediate;
    v_msg := 'no refusal';
  exception when others then
    v_msg := sqlerrm;
  end;
  perform t_assert(v_msg like 'library:product_without_a_shelf:LIB-925001%',
    'a product with no shelf is refused at commit, answered: ' || v_msg);
end $t$;

select t_assert((select count(*) from library_products where code = 'LIB-925001') = 0,
  'the refused product left nothing behind');

-- demoting the only primary shelf leaves the product without one, refused
do $t$
declare
  v_msg text;
begin
  begin
    update library_product_sections m
       set is_primary = false
      from library_products p
     where p.code = 'LIB-325001' and m.product_id = p.id;
    set constraints all immediate;
    v_msg := 'no refusal';
  exception when others then
    v_msg := sqlerrm;
  end;
  perform t_assert(v_msg like 'library:product_without_a_shelf%',
    'demoting a product''s only shelf is refused at commit, answered: ' || v_msg);
end $t$;

select t_assert((select count(*) from library_product_sections m
                   join library_products p on p.id = m.product_id
                  where p.code = 'LIB-325001' and m.is_primary) = 1,
  'the refused demotion left the primary shelf in place');

-- two primaries for one product: the partial unique index refuses the second
insert into library_sections (code, name, sort_order)
values ('dairy_325', '{"ar": "حليب وزبادي", "en": "Milk & yogurt"}', 3);
select t_assert(t_0325_err($q$
  insert into library_product_sections (product_id, section_id, is_primary)
  select p.id, s.id, true
    from library_products p, library_sections s
   where p.code = 'LIB-325001' and s.code = 'dairy_325'$q$) like '23505:%',
  'a second primary shelf for one product is refused by the index');

-- a shelf a product is not primary on is still legal: the plan keeps room for a
-- second shelf later (assumption 6)
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, false
  from library_products p, library_sections s
 where p.code = 'LIB-325001' and s.code = 'dairy_325';
select t_assert((select count(*) from library_product_sections m
                   join library_products p on p.id = m.product_id
                  where p.code = 'LIB-325001') = 2,
  'a product can sit on a second shelf, marked not primary');

-- 4. the search key, folded the repo's way -----------------------------------

insert into library_products (code, name) values
  ('LIB-325003', '{"ar": "جبنة رومي", "en": "Roumy cheese"}'),
  ('LIB-325004', '{"ar": "جبنه رومى", "en": null}');
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true
  from library_products p, library_sections s
 where p.code in ('LIB-325003', 'LIB-325004') and s.code = 'cheese_325';

select t_assert((select search_key from library_products where code = 'LIB-325003')
                like 'جبنه رومي%'
                and (select search_key from library_products where code = 'LIB-325004')
                like 'جبنه رومي%',
  'جبنة and جبنه fold to one Arabic key');

select t_assert((select search_key from library_products where code = 'LIB-325003')
                like '%rumpy cheese%' or (select search_key from library_products where code = 'LIB-325003')
                like '%roumy cheese%',
  'the key carries the English name as well as the Arabic one');

insert into library_products (code, name) values ('LIB-325005', '{"ar": "أرز مصري", "en": null}');
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true from library_products p, library_sections s
 where p.code = 'LIB-325005' and s.code = 'detergents_325';
select t_assert((select search_key from library_products where code = 'LIB-325005')
                like 'ارز%',
  'أ folds to ا, so a vendor typing ارز finds أرز');

select t_assert((select search_key_en from library_products where code = 'LIB-325003') = 'roumy cheese',
  'the English name has a key of its own, so an English prefix starts it');

-- the index the search depends on is the one that answers a prefix
select t_assert(exists (
  select 1 from pg_indexes
   where schemaname = 'public' and tablename = 'library_products'
     and indexname = 'library_products_search_key'
     and indexdef like '%text_pattern_ops%'),
  'the folded name has its own prefix index');
select t_assert(exists (
  select 1 from pg_indexes
   where schemaname = 'public' and tablename = 'library_products'
     and indexname = 'library_products_search_key_en'
     and indexdef like '%text_pattern_ops%'),
  'and so does the English name');

-- the fold is the one the customer search uses (menu_search_key, 0052), which
-- folds ؤ and ئ as well; search_norm (0078) does not, so this is the wider one
select t_assert(menu_search_key('مسؤولة') = menu_search_key('مسووله'),
  'ؤ folds to و, so a query typed with either finds the name');
select t_assert(menu_search_key('مائة') = menu_search_key('مايه'),
  'and ئ folds to ي');

-- 5. who reads, who writes ---------------------------------------------------

-- a vendor: reads
insert into auth.users (id) values ('fe325000-0000-4000-8000-0000000000f1'),
                                   ('fe325000-0000-4000-8000-0000000000f2'),
                                   ('fe325000-0000-4000-8000-0000000000f3'),
                                   ('fe325000-0000-4000-8000-0000000000f4');
insert into users (id, auth_provider) values
  ('fe325000-0000-4000-8000-0000000000f1', 'google'),
  ('fe325000-0000-4000-8000-0000000000f2', 'google'),
  ('fe325000-0000-4000-8000-0000000000f3', 'google'),
  ('fe325000-0000-4000-8000-0000000000f4', 'google');
insert into vendors (id, type_code, slug, name, status)
values ('fe325000-0000-4000-8000-0000000000e1', 'restaurant', 'lib-vendor', '{"en": "V"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role)
values ('fe325000-0000-4000-8000-0000000000e1', 'fe325000-0000-4000-8000-0000000000f1', 'owner');
insert into user_roles (user_id, role, status)
values ('fe325000-0000-4000-8000-0000000000f2', 'admin', 'approved');

select t_as_authenticated('fe325000-0000-4000-8000-0000000000f1');
select t_assert((select count(*) from library_products where code like 'LIB-3250%') = 5,
  'a vendor reads the library');
select t_assert((select count(*) from library_sections) >= 3,
  'a vendor reads the shelves');
select t_assert((select count(*) from library_product_sections) > 0,
  'a vendor reads which shelf a product is on');

-- the vendor cannot write it: no policy and no grant
select t_assert(t_0325_err($q$insert into library_products (code, name)
                             values ('LIB-925002', '{"ar": "من قِبل التاجر"}')$q$)
                like '42501:%',
  'a vendor cannot insert a product');
select t_assert(t_0325_err($q$update library_products set name = '{"ar": "تغيير"}'
                            where code = 'LIB-325001'$q$) like '42501:%',
  'a vendor cannot update a product');
select t_assert(t_0325_err($q$delete from library_products where code = 'LIB-325001'$q$)
                like '42501:%',
  'a vendor cannot delete a product');
select t_assert(t_0325_err($q$insert into library_sections (code, name)
                             values ('made_up', '{"ar": "أ", "en": "B"}')$q$)
                like '42501:%',
  'a vendor cannot add a shelf');
select t_assert(t_0325_err($q$select library_import_start('x.csv', null)$q$)
                like '42501:%',
  'a vendor cannot open an import run');

-- the run log is the admin's, not the vendor's: the row above exists and the
-- vendor still sees none of it
select t_assert((select count(*) from library_import_runs) = 0,
  'a vendor reads no import runs, not even the one that exists');

-- a customer, and a guest: nothing at all
reset role;
select t_as_authenticated('fe325000-0000-4000-8000-0000000000f3');
select t_assert((select count(*) from library_products) = 0,
  'a customer reads no products');
select t_assert((select count(*) from library_sections) = 0,
  'a customer reads no shelves');
reset role;
select t_as_anon();
select t_assert((select count(*) from library_products) = 0,
  'a guest reads no products');
reset role;

-- an admin reads, and reads the run log
select t_as_authenticated('fe325000-0000-4000-8000-0000000000f2');
select t_assert((select count(*) from library_products where code like 'LIB-3250%') = 5,
  'an admin reads the library');
select t_assert((select count(*) from library_import_runs
                  where source_file = '0325-test-import.csv') = 1,
  'an admin reads the run log, and reads the run that exists');

reset role;
rollback;
