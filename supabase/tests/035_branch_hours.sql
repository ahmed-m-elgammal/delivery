-- 0042: the vendor dashboard writes opening hours and closures.
--
-- Two things are checked here beyond the CRUD. First, a week is replaced whole:
-- a rejected row leaves the week exactly as it was, never a deleted week with
-- nothing put back. Second, the hours a vendor writes are the same hours
-- place_order enforces: a vendor that writes itself closed now is refused with
-- place_order:vendor_closed, and writing itself open again is accepted. That
-- last pair is what stops the dashboard and the ordering guard from drifting.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values
  ('f9000000-0000-4000-8000-000000000001'),
  ('f9000000-0000-4000-8000-000000000002'),
  ('f9000000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, phone) values
  ('f9000000-0000-4000-8000-000000000001', 'google', true, '01000000001'),
  ('f9000000-0000-4000-8000-000000000002', 'google', true, '01000000002'),
  ('f9000000-0000-4000-8000-000000000003', 'google', true, '01000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('f9100000-0000-4000-8000-00000000000a', 'restaurant', 'bh-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('f9100000-0000-4000-8000-00000000000b', 'restaurant', 'bh-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('f9200000-0000-4000-8000-00000000000a', 'f9100000-0000-4000-8000-00000000000a', 'main', 20),
  ('f9200000-0000-4000-8000-00000000000b', 'f9100000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('f9100000-0000-4000-8000-00000000000a', 'f9000000-0000-4000-8000-000000000001', 'owner'),
  ('f9100000-0000-4000-8000-00000000000b', 'f9000000-0000-4000-8000-000000000002', 'owner');
insert into addresses (id, user_id, line, phone, location) values
  ('f9300000-0000-4000-8000-000000000001', 'f9000000-0000-4000-8000-000000000003', 'A street', '01000000003',
   ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into items (id, vendor_id, name, is_available) values
  ('f9400000-0000-4000-8000-00000000000a', 'f9100000-0000-4000-8000-00000000000a', '{"ar": "شاي"}', true),
  ('f9400000-0000-4000-8000-00000000000b', 'f9100000-0000-4000-8000-00000000000b', '{"ar": "قهوة"}', true);
insert into item_variants (id, item_id, label, price) values
  ('f9500000-0000-4000-8000-00000000000a', 'f9400000-0000-4000-8000-00000000000a', '{}', 1000),
  ('f9500000-0000-4000-8000-00000000000b', 'f9400000-0000-4000-8000-00000000000b', '{}', 1000);

-- the error message a call answers with, or 'ok'
create or replace function t_bh(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_bh(text) to authenticated;

-- local clock time in Cairo, the basis vendor_is_open uses
create temp table bh_clk as select (now() at time zone 'Africa/Cairo')::time as t;
grant all on bh_clk to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000001"}', false);

-- the week the dashboard sends: seven days, a window around now on each
create temp table bh_open as
  select jsonb_agg(jsonb_build_object(
           'weekday', w,
           'opens', to_char((select t from bh_clk) - interval '1 hour', 'HH24:MI'),
           'closes', to_char((select t from bh_clk) + interval '1 hour', 'HH24:MI'))) as week
    from generate_series(0, 6) w;
grant all on bh_open to authenticated;
-- the same week, starting two hours from now
create temp table bh_later as
  select jsonb_agg(jsonb_build_object(
           'weekday', w,
           'opens', to_char((select t from bh_clk) + interval '2 hours', 'HH24:MI'),
           'closes', to_char((select t from bh_clk) + interval '3 hours', 'HH24:MI'))) as week
    from generate_series(0, 6) w;
grant all on bh_later to authenticated;

-- a vendor writes its own week, and the branch becomes open now
select set_branch_hours('f9200000-0000-4000-8000-00000000000a', (select week from bh_open));
select t_assert((select count(*) from branch_hours where branch_id = 'f9200000-0000-4000-8000-00000000000a') = 7,
  'seven days are written');
select t_assert((select is_open from catalog_vendor_cards('f9100000-0000-4000-8000-00000000000a')), 'the branch is open now');
select t_assert((select to_char(opens, 'HH24:MI') from branch_hours
                  where branch_id = 'f9200000-0000-4000-8000-00000000000a' and weekday = 0)
                = (select to_char(t - interval '1 hour', 'HH24:MI') from bh_clk),
  'weekday 0 is Sunday and carries the time the dashboard sent');

-- writing the week again replaces it, it does not add to it
select set_branch_hours('f9200000-0000-4000-8000-00000000000a', (select week from bh_later));
select t_assert((select count(*) from branch_hours where branch_id = 'f9200000-0000-4000-8000-00000000000a') = 7,
  'replacing a week keeps seven rows, not fourteen');
select t_assert(not (select is_open from catalog_vendor_cards('f9100000-0000-4000-8000-00000000000a')), 'and the branch is closed now');

-- a bad row is refused before anything is deleted
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-00000000000a',
  '[{"weekday": 7, "opens": "10:00", "closes": "11:00"}]')$q$) = 'set_branch_hours:invalid_hours',
  'weekday 7 is not a day');
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-00000000000a',
  '[{"weekday": 1, "opens": "ten", "closes": "11:00"}]')$q$) = 'set_branch_hours:invalid_hours',
  'a time that is not a time is refused');
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-00000000000a',
  '{"weekday": 1}')$q$) = 'set_branch_hours:invalid_hours', 'the week must be an array');
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-00000000000a',
  '[{"weekday": 1, "opens": "10:00", "closes": "11:00"},
    {"weekday": 1, "opens": "10:00", "closes": "12:00"}]')$q$) = 'set_branch_hours:duplicate_row',
  'the same opening twice in one day is refused');
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-00000000000a',
  (select jsonb_agg(jsonb_build_object('weekday', w % 7, 'opens', '10:00', 'closes', '11:00'))
     from generate_series(1, 43) w))$q$) = 'set_branch_hours:too_many_rows',
  'a week longer than a week is refused');
select t_assert((select count(*) from branch_hours where branch_id = 'f9200000-0000-4000-8000-00000000000a') = 7,
  'none of the refused calls touched the saved week');

-- only the vendor's own staff can write its hours
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-00000000000b',
  '[]')$q$) = 'set_branch_hours:not_your_branch', 'another vendor''s branch is refused');
select t_assert(t_bh($q$select set_branch_hours('f9200000-0000-4000-8000-0000000000ff',
  '[]')$q$) = 'set_branch_hours:branch_not_found', 'an unknown branch is refused');
select t_assert((select count(*) from branch_hours where branch_id = 'f9200000-0000-4000-8000-00000000000b') = 0,
  'and nothing was written for the other branch');

-- closures carry a start and an end, and a running closure closes the branch
create temp table bh_closure as
  select add_branch_closure('f9200000-0000-4000-8000-00000000000a',
    now() - interval '1 hour', now() + interval '1 hour',
    '{"ar": "عيد", "en": "Eid"}'::jsonb) as id;
grant all on bh_closure to authenticated;
select set_branch_hours('f9200000-0000-4000-8000-00000000000a', (select week from bh_open));
select t_assert(not (select is_open from catalog_vendor_cards('f9100000-0000-4000-8000-00000000000a')),
  'inside its hours but inside a closure, the branch is closed');
select t_assert((select reason ->> 'en' from branch_closures where id = (select id from bh_closure)) = 'Eid',
  'the reason is stored in both languages');
select t_assert(remove_branch_closure((select id from bh_closure)), 'the vendor can end a closure early');
select t_assert((select is_open from catalog_vendor_cards('f9100000-0000-4000-8000-00000000000a')), 'and the branch is open again');
select t_assert(t_bh($q$select add_branch_closure('f9200000-0000-4000-8000-00000000000a',
  now() + interval '1 hour', now(), null)$q$) = 'branch_closure:invalid_window',
  'a closure that ends before it starts is refused');
select t_assert(t_bh($q$select add_branch_closure('f9200000-0000-4000-8000-00000000000a',
  now(), now() + interval '400 days', null)$q$) = 'branch_closure:closure_too_long',
  'a closure longer than a year is refused');
select t_assert(t_bh($q$select add_branch_closure('f9200000-0000-4000-8000-00000000000b',
  now(), now() + interval '1 hour', null)$q$) = 'branch_closure:not_your_branch',
  'another vendor''s branch closure is refused');

-- the pair that matters: what the dashboard writes is what place_order enforces
create temp table bh_order (id uuid);
grant all on bh_order to authenticated;
select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000003"}', false);
insert into bh_order select place_order('f9300000-0000-4000-8000-000000000001',
  '[{"variant_id": "f9500000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb);
select t_assert((select count(*) from bh_order) = 1, 'an open branch takes the order');

select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000001"}', false);
select set_branch_hours('f9200000-0000-4000-8000-00000000000a', (select week from bh_later));
select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000003"}', false);
select t_assert(t_bh($q$select place_order('f9300000-0000-4000-8000-000000000001',
  '[{"variant_id": "f9500000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:vendor_closed',
  'a vendor that writes itself closed now cannot be ordered from');

select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000001"}', false);
select set_branch_hours('f9200000-0000-4000-8000-00000000000a', (select week from bh_open));
select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000003"}', false);
truncate bh_order;
insert into bh_order select place_order('f9300000-0000-4000-8000-000000000001',
  '[{"variant_id": "f9500000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb);
select t_assert((select count(*) from bh_order) = 1, 'writing itself open again takes orders again');

-- a week with no rows is a branch that never opens: allowed, and it closes it
select set_config('request.jwt.claims', '{"sub":"f9000000-0000-4000-8000-000000000001"}', false);
select set_branch_hours('f9200000-0000-4000-8000-00000000000a', '[]'::jsonb);
select t_assert(not (select is_open from catalog_vendor_cards('f9100000-0000-4000-8000-00000000000a')), 'an empty week is never open');

-- the writers are for signed-in sessions only
select t_assert(not has_function_privilege('anon', 'set_branch_hours(uuid, jsonb)', 'execute'),
  'anon cannot write hours');
select t_assert(not has_function_privilege('anon', 'add_branch_closure(uuid, timestamptz, timestamptz, jsonb)', 'execute'),
  'anon cannot write closures');
select t_assert(has_function_privilege('authenticated', 'set_branch_hours(uuid, jsonb)', 'execute'),
  'a signed-in session can');
reset role;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
