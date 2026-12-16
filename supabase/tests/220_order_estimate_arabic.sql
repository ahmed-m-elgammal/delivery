-- 0220: the Arabic sentence follows the dashboard's plural rule, at the
-- boundaries rather than in prose.
--
-- The rule: the singular for 1, the dual for 2 and only 2, the plural for 3 to
-- 10, the singular for everything else - so 11 and up, 12, 22, 102 and 112
-- included, take the singular. ar_count_noun is that rule on the server; this
-- file pins the helper at every edge and the sentence the tracking screen prints
-- at the same edges.
--
-- Each order's address sits exactly on its branch's pin, so travel is zero and
-- the estimate is the preparation alone: prep_time_min is what the number will
-- be, and accepted_at is now(), the transaction's own timestamp, so nothing
-- drifts between the fixture and the call.
--
-- Self-contained: ids use the fc220b prefix, and it rolls back.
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
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage on all sequences in schema public to authenticated;

-- inserted, not updated: this file pins the two settings it reads whether or not
-- the row is already there, so it does not depend on what another file left in
-- the table. The suite runs every file in one session, in name order.
insert into settings (key, value, description) values
  ('eta_speed_kmh', '25'::jsonb, 'Speed used for the delivery time estimate'),
  ('distance_factor', '1.3'::jsonb, 'Straight-line distance multiplier')
on conflict (key) do update set value = excluded.value;

insert into auth.users (id) values ('fc220b00-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc220b00-0000-4000-8000-000000000001', 'google', true, 'Customer 220', '01000002201');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc220bb0-0000-4000-8000-00000000000a', 'restaurant', 'estimate-220-ar',
   '{"ar": "أ", "en": "Vendor 220"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc220bc0-0000-4000-8000-00000000000a', 'fc220bb0-0000-4000-8000-00000000000a',
   'Main', '9 Road 233', array['0222222222'],
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography);

-- one order per number, its address on the branch pin so travel is zero
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    items_total, delivery_fee_total, total_payable) values
  ('fc220bd0-0000-4000-8000-000000000002', 'fc220b00-0000-4000-8000-000000000001',
   '2 min', '01099992202',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc220bd0-0000-4000-8000-000000000012', 'fc220b00-0000-4000-8000-000000000001',
   '12 min', '01099992212',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc220bd0-0000-4000-8000-000000000022', 'fc220b00-0000-4000-8000-000000000001',
   '22 min', '01099992222',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc220bd0-0000-4000-8000-000000000102', 'fc220b00-0000-4000-8000-000000000001',
   '102 min', '01099992302',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc220bd0-0000-4000-8000-000000000112', 'fc220b00-0000-4000-8000-000000000001',
   '112 min', '01099992312',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000);

insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, fulfilment,
                         delivery_mode, status_code, items_total, prep_time_min,
                         accepted_at, ready_at, delivery_fee_step) values
  ('fc220be0-0000-4000-8000-000000000002', 'fc220bd0-0000-4000-8000-000000000002',
   'fc220bb0-0000-4000-8000-00000000000a', 'fc220bc0-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 2, now(), null, 2000),
  ('fc220be0-0000-4000-8000-000000000012', 'fc220bd0-0000-4000-8000-000000000012',
   'fc220bb0-0000-4000-8000-00000000000a', 'fc220bc0-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 12, now(), null, 2000),
  ('fc220be0-0000-4000-8000-000000000022', 'fc220bd0-0000-4000-8000-000000000022',
   'fc220bb0-0000-4000-8000-00000000000a', 'fc220bc0-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 22, now(), null, 2000),
  ('fc220be0-0000-4000-8000-000000000102', 'fc220bd0-0000-4000-8000-000000000102',
   'fc220bb0-0000-4000-8000-00000000000a', 'fc220bc0-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 102, now(), null, 2000),
  ('fc220be0-0000-4000-8000-000000000112', 'fc220bd0-0000-4000-8000-000000000112',
   'fc220bb0-0000-4000-8000-00000000000a', 'fc220bc0-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 112, now(), null, 2000);

set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc220b00-0000-4000-8000-000000000001"}', false);

-- ===== the helper's branch at every edge, in the dashboard's rule =====
select t_assert(
  ar_count_noun(1, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = 'دقيقة',
  'one is the singular, with no number in front of it');
select t_assert(
  ar_count_noun(2, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = 'دقيقتين',
  'two is the dual, and it is the only number that is');
select t_assert(
  ar_count_noun(3, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '3 دقائق',
  'three is the plural');
select t_assert(
  ar_count_noun(10, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '10 دقائق',
  'ten is still the plural, which is the last number that is');
select t_assert(
  ar_count_noun(11, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '11 دقيقة',
  'eleven is the singular');
select t_assert(
  ar_count_noun(12, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '12 دقيقة',
  'twelve is the singular: the dual does not follow the last digit');
select t_assert(
  ar_count_noun(21, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '21 دقيقة',
  'twenty-one is the singular');
select t_assert(
  ar_count_noun(22, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '22 دقيقة',
  'twenty-two is the singular, not the dual - the case this file exists for');
select t_assert(
  ar_count_noun(23, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '23 دقيقة',
  'twenty-three is the singular');
select t_assert(
  ar_count_noun(101, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '101 دقيقة',
  'a hundred and one is the singular');
select t_assert(
  ar_count_noun(102, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '102 دقيقة',
  'a hundred and two is the singular');
select t_assert(
  ar_count_noun(112, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '112 دقيقة',
  'a hundred and twelve is the singular');
select t_assert(
  ar_count_noun(202, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '202 دقيقة',
  'two hundred and two is the singular: no compound takes the dual');
select t_assert(
  ar_count_noun(0, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة') = '0 دقيقة',
  'zero goes to the many form, which is what ar-counts-plural records for it');

-- ===== and the sentence the screen prints, at the same edges =====
select t_assert(
  (select order_estimate('fc220bd0-0000-4000-8000-000000000002') ->> 'ar')
    = 'حوالي دقيقتين',
  'two minutes reads as the dual in the sentence');
select t_assert(
  (select order_estimate('fc220bd0-0000-4000-8000-000000000012') ->> 'ar')
    = 'حوالي 12 دقيقة',
  'twelve minutes reads as the singular');
select t_assert(
  (select order_estimate('fc220bd0-0000-4000-8000-000000000022') ->> 'ar')
    = 'حوالي 22 دقيقة',
  'twenty-two minutes reads as the singular - the case that was reported');
select t_assert(
  (select order_estimate('fc220bd0-0000-4000-8000-000000000102') ->> 'ar')
    = 'حوالي 102 دقيقة',
  'a hundred and two minutes reads as the singular');
select t_assert(
  (select order_estimate('fc220bd0-0000-4000-8000-000000000112') ->> 'ar')
    = 'حوالي 112 دقيقة',
  'a hundred and twelve minutes reads as the singular');
-- the numbers themselves, so a sentence that is right by luck is caught
select t_assert(
  (select (order_estimate('fc220bd0-0000-4000-8000-000000000022') ->> 'minutes')::int) = 22,
  'the twenty-two minute fixture really estimates at twenty-two');

reset role;
rollback;
