-- 0327: the import, and the run that changes nothing.
--
-- What this file holds shut:
--   1. a batch writes its shelves, its products and their primary shelf rows,
--      and reports what it wrote;
--   2. the same batch again reports every row unchanged - three unchanged,
--      zero added, zero updated - and leaves updated_at exactly where it was;
--   3. a changed name lands as an update on the same row, never a second one;
--   4. a product the file no longer has is switched off, not deleted;
--   5. a batch naming a shelf that does not exist is refused, and leaves
--      nothing behind;
--   6. a vendor's session cannot call any of it.
--
-- Rolls back. Ids use the fe327 prefix.

create or replace function t_0327_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

reset role;
begin;

-- 1. one batch ---------------------------------------------------------------

create temporary table t_0327_out (step text primary key, v jsonb);
insert into t_0327_out
select 'run', to_jsonb(library_import_start('products-test.csv', repeat('a', 64)));

select t_assert((select count(*) from library_import_runs
                  where source_file = 'products-test.csv') = 1,
  'a run opens with one row');

insert into t_0327_out select 'first', library_import_apply((select (v #>> '{}')::uuid from t_0327_out where step = 'run'),
  '[
     {"code": "cheese_327", "name": {"ar": "أجبان", "en": "Cheese"}, "sort_order": 1},
     {"code": "detergents_327", "name": {"ar": "منظفات", "en": "Detergents"}, "sort_order": 2}
   ]'::jsonb,
  '[
     {"code": "LIB-327001", "name": {"ar": "جبنة بيضاء", "en": "White cheese"},
      "photo_key": "library/fe327000-0000-4000-8000-000000000001/fe327000-0000-4000-8000-0000000000a1.webp",
      "price_hint": 32000, "source_shops": 3, "english_status": "ok",
      "size_stated": true, "flags": [], "shelf_code": "cheese_327"},
     {"code": "LIB-327002", "name": {"ar": "منظف أرضيات", "en": null},
      "photo_key": null, "price_hint": null, "source_shops": 1,
      "english_status": "blank", "size_stated": false,
      "flags": ["english outlier"], "shelf_code": "detergents_327"},
     {"code": "LIB-327003", "name": {"ar": "جبنة رومي", "en": "Roumy cheese"},
      "photo_key": null, "price_hint": 41050, "source_shops": 2,
      "english_status": "filled", "size_stated": false, "flags": [],
      "shelf_code": "cheese_327"}
   ]'::jsonb);

select t_assert(((select v from t_0327_out where step = 'first') ->> 'added')::int = 3,
  'three products are added, answered: ' || (select v::text from t_0327_out where step = 'first'));
select t_assert(((select v from t_0327_out where step = 'first') ->> 'sections')::int = 2,
  'two shelves are written');
select t_assert((select count(*) from library_products where code like 'LIB-3270%') = 3,
  'three product rows exist');
select t_assert((select count(*) from library_product_sections m
                   join library_products p on p.id = m.product_id
                  where m.is_primary and p.code like 'LIB-3270%') = 3,
  'every product has its primary shelf row');
select t_assert((select s.code from library_product_sections m
                   join library_products p on p.id = m.product_id
                   join library_sections s on s.id = m.section_id
                  where p.code = 'LIB-327003' and m.is_primary) = 'cheese_327',
  'the product lands on the shelf the file names');

-- 2. the same batch again ----------------------------------------------------

create temporary table t_0327_before as
  select code, updated_at from library_products where code like 'LIB-3270%';

insert into t_0327_out select 'second', library_import_apply((select (v #>> '{}')::uuid from t_0327_out where step = 'run'),
  '[
     {"code": "cheese_327", "name": {"ar": "أجبان", "en": "Cheese"}, "sort_order": 1},
     {"code": "detergents_327", "name": {"ar": "منظفات", "en": "Detergents"}, "sort_order": 2}
   ]'::jsonb,
  '[
     {"code": "LIB-327001", "name": {"ar": "جبنة بيضاء", "en": "White cheese"},
      "photo_key": "library/fe327000-0000-4000-8000-000000000001/fe327000-0000-4000-8000-0000000000a1.webp",
      "price_hint": 32000, "source_shops": 3, "english_status": "ok",
      "size_stated": true, "flags": [], "shelf_code": "cheese_327"},
     {"code": "LIB-327002", "name": {"ar": "منظف أرضيات", "en": null},
      "photo_key": null, "price_hint": null, "source_shops": 1,
      "english_status": "blank", "size_stated": false,
      "flags": ["english outlier"], "shelf_code": "detergents_327"},
     {"code": "LIB-327003", "name": {"ar": "جبنة رومي", "en": "Roumy cheese"},
      "photo_key": null, "price_hint": 41050, "source_shops": 2,
      "english_status": "filled", "size_stated": false, "flags": [],
      "shelf_code": "cheese_327"}
   ]'::jsonb);

select t_assert(((select v from t_0327_out where step = 'second') ->> 'added')::int = 0,
  'a second identical run adds nothing, answered: ' || (select v::text from t_0327_out where step = 'second'));
select t_assert(((select v from t_0327_out where step = 'second') ->> 'updated')::int = 0,
  'a second identical run updates nothing');
select t_assert(((select v from t_0327_out where step = 'second') ->> 'unchanged')::int = 3,
  'a second identical run reports three unchanged');
select t_assert((select count(*) from library_products where code like 'LIB-3270%') = 3,
  'still three rows: the code is the key, so nothing duplicated');
select t_assert((select count(*) from library_sections where code in ('cheese_327', 'detergents_327')) = 2,
  'still two shelves');
select t_assert(not exists (
  select 1 from library_products p join t_0327_before b on b.code = p.code
   where p.updated_at is distinct from b.updated_at),
  'a second identical run moves no updated_at: an unchanged row is not written at all');

-- 3. a change lands on the same row ------------------------------------------

insert into t_0327_out select 'changed', library_import_apply((select (v #>> '{}')::uuid from t_0327_out where step = 'run'), '[]'::jsonb,
  '[
     {"code": "LIB-327001", "name": {"ar": "جبنة بيضاء كبيرة", "en": "White cheese"},
      "photo_key": "library/fe327000-0000-4000-8000-000000000001/fe327000-0000-4000-8000-0000000000a1.webp",
      "price_hint": 34000, "source_shops": 3, "english_status": "ok",
      "size_stated": true, "flags": [], "shelf_code": "cheese_327"}
   ]'::jsonb);
select t_assert(((select v from t_0327_out where step = 'changed') ->> 'updated')::int = 1,
  'a changed name is one update, answered: ' || (select v::text from t_0327_out where step = 'changed'));
select t_assert((select name ->> 'ar' from library_products where code = 'LIB-327001')
                = 'جبنة بيضاء كبيرة',
  'the new name is on the same row');
select t_assert((select count(*) from library_products where code = 'LIB-327001') = 1,
  'and there is still exactly one row for the code');

-- a product whose name and its shelf both change in one batch: the demote has
-- to happen or the promote makes a second primary and the batch is refused
insert into t_0327_out select 'moved', library_import_apply(
  (select (v #>> '{}')::uuid from t_0327_out where step = 'run'),
  '[{"code": "dairy_327", "name": {"ar": "حليب وزبادي", "en": "Milk & yogurt"}, "sort_order": 3}]'::jsonb,
  '[{"code": "LIB-327001", "name": {"ar": "جبنة بيضاء كبيرة جداً", "en": "White cheese"},
     "photo_key": "library/fe327000-0000-4000-8000-000000000001/fe327000-0000-4000-8000-0000000000a1.webp",
     "price_hint": 34000, "source_shops": 3, "english_status": "ok",
     "size_stated": true, "flags": [], "shelf_code": "dairy_327"}]'::jsonb);
select t_assert(((select v from t_0327_out where step = 'moved') ->> 'updated')::int = 1,
  'a product that changed its name and its shelf is one update, answered: '
  || (select v::text from t_0327_out where step = 'moved'));
select t_assert((select name ->> 'ar' from library_products where code = 'LIB-327001')
                = 'جبنة بيضاء كبيرة جداً',
  'the new name landed');
select t_assert((select s.code from library_product_sections m
                   join library_products p on p.id = m.product_id
                   join library_sections s on s.id = m.section_id
                  where p.code = 'LIB-327001' and m.is_primary) = 'dairy_327',
  'and the new shelf is the primary one');
select t_assert((select count(*) from library_product_sections m
                   join library_products p on p.id = m.product_id
                  where p.code = 'LIB-327001' and m.is_primary) = 1,
  'with exactly one primary row, not two');

-- 4. retirement --------------------------------------------------------------

-- enough products of this file's own that the shrink threshold can be crossed
-- without leaning on rows another file left behind: 60 more rows is a library
-- where retiring 57 of them is more than a twentieth
insert into library_products (code, name)
select 'LIB-327' || (100 + g)::text, jsonb_build_object('ar', 'صنف رقم ' || g)
  from generate_series(1, 60) g;
insert into library_product_sections (product_id, section_id, is_primary)
select p.id, s.id, true
  from library_products p, library_sections s
 where p.code like 'LIB-3271%' and s.code = 'cheese_327';
select t_assert((select count(*) from library_products where code like 'LIB-3271%') = 60,
  'sixty products of this file''s own are in the library');

-- every active product the file no longer lists is retired, including rows an
-- earlier file in the suite left behind: that is what the statement is for.
-- a run that would switch off most of the library is refused unless it says so:
-- a short but well-formed file must not take the library dark
select t_assert(t_0327_err($q$select library_import_retire(
    (select id from library_import_runs order by started_at desc limit 1),
    '["LIB-327001", "LIB-327003"]'::jsonb, '["cheese_327", "detergents_327"]'::jsonb)$q$)
  like '%library_import_retire:shrinks_the_library%',
  'a retire that would switch off more than a twentieth of the library is refused');
select t_assert((select is_active from library_products where code = 'LIB-327002'),
  'and nothing was retired by the refusal');

select t_assert((library_import_retire((select (v #>> '{}')::uuid from t_0327_out where step = 'run'),
                    '["LIB-327001", "LIB-327003"]'::jsonb,
                    '["cheese_327", "detergents_327"]'::jsonb, true) ->> 'products')::int >= 1,
  'with allow_shrink the same retire runs');
select t_assert(not (select is_active from library_products where code = 'LIB-327002'),
  'the retired product is switched off');
select t_assert((select count(*) from library_products where code = 'LIB-327002') = 1,
  'and it is still there: a retired product is never deleted');
select t_assert((select is_active from library_products where code = 'LIB-327001'),
  'a product the file still has stays on');

-- a retire with nothing to go on is refused, because it would empty the library
select t_assert(t_0327_err($q$select library_import_retire(
    (select id from library_import_runs order by started_at desc limit 1), '[]'::jsonb,
    '["cheese_327"]'::jsonb, true)$q$) like '%library_import_retire:codes_required%',
  'a retire with an empty product list is refused');
select t_assert(t_0327_err($q$select library_import_retire(
    (select id from library_import_runs order by started_at desc limit 1), '["LIB-327001"]'::jsonb,
    '[]'::jsonb, true)$q$) like '%library_import_retire:section_codes_required%',
  'a retire with an empty shelf list is refused');
select t_assert((select is_active from library_products where code = 'LIB-327003'),
  'and neither refusal retired anything');

-- a batch with nothing in it is refused too
select t_assert(t_0327_err($q$select library_import_apply(
    (select id from library_import_runs order by started_at desc limit 1), '[]'::jsonb, '[]'::jsonb)$q$)
  like '%library_import_apply:nothing_to_write%',
  'an empty batch is refused');

-- 5. a batch that cannot land leaves nothing ---------------------------------

select t_assert(t_0327_err($q$
  select library_import_apply((select id from library_import_runs order by started_at desc limit 1),
    '[]'::jsonb,
    '[{"code": "LIB-327009", "name": {"ar": "بلا رف"}, "shelf_code": "no_such_shelf"}]'::jsonb)$q$)
  like '%library_import_apply:unknown_shelf:no_such_shelf%',
  'a batch naming a shelf that does not exist is refused by name');
select t_assert((select count(*) from library_products where code = 'LIB-327009') = 0,
  'and the product in it is not written');

-- 6. the run closes, and only the service key could have done any of this ----

insert into t_0327_out select 'finished', library_import_finish((select (v #>> '{}')::uuid from t_0327_out where step = 'run'),
  '{"skipped": 10, "photos_uploaded": 95339, "photo_bytes": 1301664441}'::jsonb);
select t_assert(((select v from t_0327_out where step = 'finished') ->> 'finished_at') is not null, 'the run is closed');
select t_assert(((select v from t_0327_out where step = 'finished') ->> 'products_added')::int = 3,
  'the run row carries what the run wrote');
select t_assert(((select v from t_0327_out where step = 'finished') ->> 'products_skipped')::int = 10,
  'the run row carries the rows the file dropped');

insert into auth.users (id) values ('fe327000-0000-4000-8000-0000000000f1');
insert into users (id, auth_provider) values ('fe327000-0000-4000-8000-0000000000f1', 'google');
insert into vendors (id, type_code, slug, name, status)
values ('fe327000-0000-4000-8000-0000000000e1', 'restaurant', 'lib-import', '{"en": "V"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role)
values ('fe327000-0000-4000-8000-0000000000e1', 'fe327000-0000-4000-8000-0000000000f1', 'owner');

select t_as_authenticated('fe327000-0000-4000-8000-0000000000f1');
select t_assert(t_0327_err($q$select library_import_apply(gen_random_uuid(), '[]'::jsonb, '[]'::jsonb)$q$)
                like '42501:%',
  'a vendor cannot run a batch');
select t_assert(t_0327_err($q$select library_import_retire(gen_random_uuid(), '[]'::jsonb, '[]'::jsonb, true)$q$)
                like '42501:%',
  'a vendor cannot retire a product');
select t_assert(t_0327_err($q$select library_import_start('x.csv', null)$q$) like '42501:%',
  'a vendor cannot open a run');

reset role;
rollback;
