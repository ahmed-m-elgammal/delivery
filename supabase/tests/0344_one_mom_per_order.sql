-- 0344: one mom per order, and her bag shares with nobody.
--
-- Asked the way the customer meets it: the quote refuses first, placement
-- refuses too, and neither stops her own order or a two-restaurant order.
--
-- Self-contained on the fb344 prefix, rolls back, creates no temp tables.

reset role;
begin;
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
grant usage on schema public to authenticated;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '3' where key = 'max_vendors_per_cart';

create or replace function t_msg_0344(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlerrm;
end $f$;
grant execute on function t_msg_0344(text) to authenticated;

insert into auth.users (id) values ('fb344000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('fb344000-0000-4000-8000-000000000001', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('fb344100-0000-4000-8000-000000000001', 'fb344000-0000-4000-8000-000000000001',
   'A street', '01034400001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb344200-0000-4000-8000-00000000000a', 'home_kitchen', 'fb344-mom', '{"ar": "أم أحمد"}', 'active', 'platform_riders'),
  ('fb344200-0000-4000-8000-00000000000b', 'restaurant', 'fb344-shop', '{"en": "Shop"}', 'active', 'platform_riders'),
  ('fb344200-0000-4000-8000-00000000000c', 'restaurant', 'fb344-shop2', '{"en": "Shop 2"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb344300-0000-4000-8000-00000000000a', 'fb344200-0000-4000-8000-00000000000a', 'home', 'Her street 4', array['01034400002'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 35),
  ('fb344300-0000-4000-8000-00000000000b', 'fb344200-0000-4000-8000-00000000000b', 'main', 'Shop street 9', array['0223440001'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20),
  ('fb344300-0000-4000-8000-00000000000c', 'fb344200-0000-4000-8000-00000000000c', 'main', 'Shop street 10', array['0223440002'], ST_GeogFromText('SRID=4326;POINT(31.24 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b, w, '00:00', '00:00' from unnest(array[
    'fb344300-0000-4000-8000-00000000000a'::uuid,
    'fb344300-0000-4000-8000-00000000000b'::uuid,
    'fb344300-0000-4000-8000-00000000000c'::uuid]) b, generate_series(0, 6) w;
insert into items (id, vendor_id, name) values
  ('fb344400-0000-4000-8000-000000000001', 'fb344200-0000-4000-8000-00000000000a', '{"ar": "كشري"}'),
  ('fb344400-0000-4000-8000-000000000002', 'fb344200-0000-4000-8000-00000000000b', '{"ar": "ب"}'),
  ('fb344400-0000-4000-8000-000000000003', 'fb344200-0000-4000-8000-00000000000c', '{"ar": "ج"}');
insert into item_variants (id, item_id, label, price) values
  ('fb344500-0000-4000-8000-000000000001', 'fb344400-0000-4000-8000-000000000001', '{}', 5000),
  ('fb344500-0000-4000-8000-000000000002', 'fb344400-0000-4000-8000-000000000002', '{}', 5000),
  ('fb344500-0000-4000-8000-000000000003', 'fb344400-0000-4000-8000-000000000003', '{}', 5000);

select t_as_authenticated('fb344000-0000-4000-8000-000000000001');

-- ---- her and another shop, refused at the quote -------------------------
select t_assert(t_msg_0344($q$select quote_cart('fb344100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb344500-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "fb344500-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb,
  'delivery')$q$) = 'quote_cart:one_home_kitchen',
  'a cart holding her and another shop is refused at the quote');

-- ---- and again at placement ---------------------------------------------
select t_assert(t_msg_0344($q$select place_order('fb344100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb344500-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "fb344500-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb)$q$)
  = 'place_order:one_home_kitchen',
  'and placement refuses it as well, so no caller can skip the quote');

-- ---- the other order of the same two, so it is the type and not the count
select t_assert(t_msg_0344($q$select quote_cart('fb344100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb344500-0000-4000-8000-000000000002", "quantity": 1},
    {"variant_id": "fb344500-0000-4000-8000-000000000003", "quantity": 1}]'::jsonb,
  'delivery')$q$) = 'ok',
  'two restaurants in one cart are still quoted');

-- ---- her alone is fine --------------------------------------------------
select t_assert(t_msg_0344($q$select quote_cart('fb344100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb344500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  'delivery')$q$) = 'ok',
  'her own order is quoted');
select t_assert(t_msg_0344($q$select place_order('fb344100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb344500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb)$q$) <> 'place_order:one_home_kitchen',
  'and her own order is placed');

rollback;
