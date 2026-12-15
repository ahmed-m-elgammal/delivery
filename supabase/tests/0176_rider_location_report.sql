-- 0176: the rider position writer.
-- Holds down: the permission shape (anonymous, plain customer, approved rider
-- with no riders row are refused; an offline rider is answered, not refused);
-- the interval clamp to 5..300 from whatever the setting holds, and an unset
-- setting writing nothing; the offline stop; a poor fix, a made-up point and a
-- stale fix dropped without touching the stored row; one row per rider, moved
-- in place; the RLS the table already had (own row, admin reads); and the
-- payoff, which is rider_pool's distance sort with a row and without one.
-- Runs as the authenticated role, rolls back. Ids use the fc2 prefix.
reset role;
begin;

create or replace function t_rows_0176(p_sql text) returns int
language plpgsql as $f$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
exception when others then
  return -1;
end $f$;

-- 1 customer, 2 rider online, 3 rider offline, 4 vendor-linked rider online,
-- 5 admin, 6 approved rider with no riders row
insert into auth.users (id)
  select ('fc200000-0000-4000-8000-00000000000' || i)::uuid from generate_series(1, 6) i;
insert into users (id, auth_provider, profile_complete, display_name, phone)
  select ('fc200000-0000-4000-8000-00000000000' || i)::uuid, 'google', true,
         case i when 1 then 'Loc Customer' else 'Loc Rider ' || i end, '0100000010' || i
    from generate_series(1, 6) i;
insert into user_roles (user_id, role, status) values
  ('fc200000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc200000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fc200000-0000-4000-8000-000000000004', 'rider', 'approved'),
  ('fc200000-0000-4000-8000-000000000005', 'admin', 'approved'),
  ('fc200000-0000-4000-8000-000000000006', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc201000-0000-4000-8000-00000000000a', 'restaurant', 'loc-v',
   '{"ar": "مطعم", "en": "Loc Vendor"}', 'active');
insert into riders (user_id, is_online, vendor_id) values
  ('fc200000-0000-4000-8000-000000000002', true, null),
  ('fc200000-0000-4000-8000-000000000003', false, null),
  ('fc200000-0000-4000-8000-000000000004', true, 'fc201000-0000-4000-8000-00000000000a');
-- no riders row for 6 on purpose


-- The settings row and the riders flag are written by the owner: the test runs
-- as the authenticated role, and both tables are guarded by RLS with no update
-- policy (0017), so an update from there would silently change nothing.
create or replace function pg_temp.set_interval_0176(p_value jsonb) returns void
language sql security definer set search_path = public, pg_temp as $f$
  update settings set value = p_value where key = 'rider_location_interval_s'
$f$;

create or replace function pg_temp.set_online_0176(p_user uuid, p_online boolean) returns void
language sql security definer set search_path = public, pg_temp as $f$
  update riders set is_online = p_online where user_id = p_user
$f$;

-- what the setting held when this file started, so it goes back exactly
create temp table interval_was_0176 as
  select value as v from settings where key = 'rider_location_interval_s';
select t_assert((select v #>> '{}' from interval_was_0176) = '30',
  '0176 seeds the interval Ali set: 30 seconds, not an empty key');

-- ===== the permission shape: what is refused, and with which code =====
set role authenticated;
select set_config('request.jwt.claims', '', false);
select t_assert(t_ms($q$select rider_report_location(30.0, 31.2)$q$)
                = 'rider_order:not_signed_in', 'an anonymous session cannot write a position');
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select rider_report_location(30.0, 31.2)$q$)
                = 'rider_order:not_a_rider', 'a plain customer cannot write a position');
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms($q$select rider_report_location(30.0, 31.2)$q$)
                = 'rider:no_rider_row', 'an approved rider with no riders row is told so');

-- ===== an unset interval writes nothing, and says why =====
select pg_temp.set_interval_0176('null'::jsonb);
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000002"}', false);
create temp table unset_ans as select rider_report_location(30.0, 31.2, 40) as j;
select t_assert((select (j ->> 'stored')::boolean from unset_ans) = false
            and (select j ->> 'reason' from unset_ans) = 'not_configured'
            and (select j -> 'interval_s' from unset_ans) = 'null'::jsonb,
  'an unset interval is not a default: nothing is written and the answer says so');
select t_assert((select count(*) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 0,
  'and no row appeared');

-- ===== the interval is clamped to the bounds 0049 enforces =====
select pg_temp.set_interval_0176('1'::jsonb);
create temp table low_ans as select rider_report_location(30.0, 31.2, 40) as j;
select t_assert((select (j ->> 'interval_s')::int from low_ans) = 5,
  'a setting of 1 second is answered as 5, so a bad value cannot make a phone send every second');
select pg_temp.set_interval_0176('10000'::jsonb);
create temp table high_ans as select rider_report_location(30.0, 31.2, 40) as j;
select t_assert((select (j ->> 'interval_s')::int from high_ans) = 300,
  'and 10000 seconds as 300');

-- ===== one row per rider, moved in place =====
select pg_temp.set_interval_0176('30'::jsonb);
create temp table ok_ans as select rider_report_location(30.0, 31.2, 40) as j;
select t_assert((select (j ->> 'stored')::boolean from ok_ans)
            and (select (j ->> 'interval_s')::int from ok_ans) = 30,
  'an online rider with a good fix is stored at the setting''s interval');
select t_assert((select round(st_y(location::geometry)::numeric, 6) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 30.0
            and (select round(st_x(location::geometry)::numeric, 6) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 31.2,
  'the point is stored as the caller sent it, latitude and longitude the right way round');
create temp table moved_ans as select rider_report_location(30.5, 31.4, 25) as j;
select t_assert((select (j ->> 'stored')::boolean from moved_ans), 'a second report is stored');
select t_assert((select count(*) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 1
            and (select round(st_y(location::geometry)::numeric, 6) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 30.5,
  'one row per rider, moved in place: the table stays the size of the roster');
select t_assert((select accuracy_m from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 25,
  'and the accuracy the device reported comes with it');

-- ===== a fix the server will not stand behind leaves the row alone =====
create temp table poor_ans as select rider_report_location(30.9, 31.9, 500) as j;
select t_assert((select (j ->> 'stored')::boolean from poor_ans) = false
            and (select j ->> 'reason' from poor_ans) = 'poor_accuracy',
  'a 500 m fix is dropped, not stored');
create temp table zero_ans as select rider_report_location(0, 0, 10) as j;
select t_assert((select j ->> 'reason' from zero_ans) = 'bad_point',
  'the (0,0) a phone reports before it has a fix is not a place in the Gulf of Guinea');
create temp table range_ans as select rider_report_location(91, 31.2, 10) as j;
select t_assert((select j ->> 'reason' from range_ans) = 'bad_point',
  'and neither is a latitude past the pole');
create temp table stale_ans as
  select rider_report_location(30.9, 31.9, 10, now() - interval '120 seconds') as j;
select t_assert((select j ->> 'reason' from stale_ans) = 'stale',
  'a fix older than three intervals is stale');
select t_assert((select round(st_y(location::geometry)::numeric, 6) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 30.5
            and (select accuracy_m from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 25,
  'a refused fix never overwrites the position that was accepted');
create temp table aged_ans as
  select rider_report_location(30.0, 31.2, 40, now() - interval '60 seconds') as j;
select t_assert((select (j ->> 'stored')::boolean from aged_ans),
  'a fix inside the window is still stored: a phone that sends late is not a phone that lies');
create temp table future_ans as
  select rider_report_location(30.0, 31.2, 40, now() + interval '1 hour') as j;
select t_assert((select (j ->> 'stored')::boolean from future_ans),
  'a clock ahead of the server is read as now, not as a reason to refuse');

-- ===== offline writes nothing, and says why without an error =====
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000003"}', false);
create temp table off_ans as select rider_report_location(30.0, 31.2, 40) as j;
select t_assert((select (j ->> 'stored')::boolean from off_ans) = false
            and (select j ->> 'reason' from off_ans) = 'offline'
            and (select (j ->> 'interval_s')::int from off_ans) = 30,
  'an offline rider is answered offline, with the interval, and no exception to show');
select t_assert((select count(*) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000003') = 0,
  'and going offline writes no row');

-- ===== a vendor's own rider is still a rider with a position =====
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000004"}', false);
create temp table vendor_ans as select rider_report_location(30.0, 31.2, 40) as j;
select t_assert((select (j ->> 'stored')::boolean from vendor_ans),
  'a vendor-linked rider writes their own position: the board reads every rider, and 0109 refuses them the pool, not a pin');

-- ===== RLS: own row, admin reads, nobody else =====
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000003"}', false);
select t_assert((select count(*) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 0,
  'one rider cannot read another rider''s position');
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000005"}', false);
select t_assert((select count(*) from rider_locations
                  where rider_id = 'fc200000-0000-4000-8000-000000000002') = 1,
  'an admin reads it, which is what the board does');
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000002"}', false);
select t_assert(t_rows_0176($q$update rider_locations set accuracy_m = 5
                              where rider_id = 'fc200000-0000-4000-8000-000000000002'$q$) = 0,
  'the policy is select only: a client cannot move its own pin around the function');
select t_assert(t_rows_0176($q$insert into rider_locations (rider_id, location)
                              values ('fc200000-0000-4000-8000-000000000003',
                                      ST_GeogFromText('SRID=4326;POINT(31.2 30.0)'))$q$) = -1,
  'and cannot write a row at all: there is no insert policy, so the database refuses it');

-- ===== the payoff: rider_pool sorts by a distance that now exists =====
reset role;
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc202000-0000-4000-8000-00000000000a', 'fc201000-0000-4000-8000-00000000000a',
   'Near', 'Near St', array['0222222222'], ST_GeogFromText('SRID=4326;POINT(31.21 30.00)')),
  ('fc202000-0000-4000-8000-00000000000b', 'fc201000-0000-4000-8000-00000000000a',
   'Far', 'Far St', array['0222222223'], ST_GeogFromText('SRID=4326;POINT(31.30 30.00)'));
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call) values
  ('fc203000-0000-4000-8000-000000000001', 'fc200000-0000-4000-8000-000000000001',
   '12 Nile St', '01000000101', 5000, 2500, 0, 7500, false),
  ('fc203000-0000-4000-8000-000000000002', 'fc200000-0000-4000-8000-000000000001',
   '12 Nile St', '01000000101', 5000, 2500, 0, 7500, false);
-- the near branch belongs to the order that has waited longer, so "nearest
-- first" and "oldest ready first" disagree and the sort has to choose
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct,
                         needs_preparation) values
  ('fc204000-0000-4000-8000-000000000001', 'fc203000-0000-4000-8000-000000000001',
   'fc201000-0000-4000-8000-00000000000a', 'fc202000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 5000, 0, 0, null,
   now() - interval '2 minutes', 20, false),
  ('fc204000-0000-4000-8000-000000000002', 'fc203000-0000-4000-8000-000000000002',
   'fc201000-0000-4000-8000-00000000000a', 'fc202000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 5000, 0, 0, null,
   now() - interval '1 minute', 20, false);

create or replace function pg_temp.pool_mine_0176() returns jsonb language sql as $$
  select jsonb_set(rider_pool(), '{orders}', coalesce((
           select jsonb_agg(e order by ord)
             from jsonb_array_elements(rider_pool() -> 'orders') with ordinality t(e, ord)
            where e ->> 'order_id' like 'fc203000-0000-4000-8000-0000000000%'), '[]'::jsonb))
$$;

set role authenticated;
-- no row at all: the sort falls back to ready time and every distance is null
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000003"}', false);
select pg_temp.set_online_0176('fc200000-0000-4000-8000-000000000003', true);
create temp table pool_none as select pg_temp.pool_mine_0176() as j;
select t_assert((select j -> 'orders' -> 0 ->> 'order_id' from pool_none)
                = 'fc203000-0000-4000-8000-000000000001',
  'with no location row the older order comes first, which is ready time');
select t_assert((select count(*) from pool_none, jsonb_array_elements(j -> 'orders') e
                  where e ->> 'distance_m' is null) = 2,
  'and every distance is null: nothing is guessed');

-- a row at the near branch: the nearer order moves to the front, with a distance
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000002"}', false);
select rider_report_location(30.00, 31.20, 40);
create temp table pool_near as select pg_temp.pool_mine_0176() as j;
select t_assert((select j -> 'orders' -> 0 ->> 'order_id' from pool_near)
                = 'fc203000-0000-4000-8000-000000000001',
  'a rider standing by the near branch sees that order first');
select t_assert((select (j -> 'orders' -> 0 ->> 'distance_m')::int from pool_near) between 900 and 1000,
  'and the card carries the distance: 0.01 degrees of longitude at this latitude');
select t_assert((select (j -> 'orders' -> 1 ->> 'distance_m')::int from pool_near) > 9000,
  'the far branch is a real distance away, not a copy of the near one');

-- a row on the other side of the city: the sort follows the rider, not ready time
select rider_report_location(30.00, 31.35, 40);
create temp table pool_far as select pg_temp.pool_mine_0176() as j;
select t_assert((select j -> 'orders' -> 0 ->> 'order_id' from pool_far)
                = 'fc203000-0000-4000-8000-000000000002',
  'from the far side the newer order is the nearer one and comes first');

-- and with the row gone the sort is back to ready time, so the change above
-- came from the position and not from something else
reset role;
delete from rider_locations where rider_id = 'fc200000-0000-4000-8000-000000000002';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc200000-0000-4000-8000-000000000002"}', false);
create temp table pool_gone as select pg_temp.pool_mine_0176() as j;
select t_assert((select j -> 'orders' -> 0 ->> 'order_id' from pool_gone)
                = 'fc203000-0000-4000-8000-000000000001'
            and (select count(*) from pool_gone, jsonb_array_elements(j -> 'orders') e
                  where e ->> 'distance_m' is null) = 2,
  'with the row gone the pool is ordered by ready time again and the distances are null again');

-- ===== the setting goes back where it was found =====
-- as the owner: the temp table was created before the role switch, and a temp
-- schema is not readable from another role
reset role;
select pg_temp.set_interval_0176((select v from interval_was_0176));

rollback;
