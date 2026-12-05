-- 0085: admin_dispatch_gaps. A part waits for a rider from the moment it is
-- ready, not from the moment it is placed. The fixture places three
-- platform-rider orders and moves one part to ready, one to accepted, leaving
-- one placed. The waiting list must hold the ready part alone, and its count
-- must be one. Rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- the admin who is allowed to call the guarded RPC
insert into auth.users (id) values ('9f400000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('9f400000-0000-4000-8000-000000000001', 'google', true);
insert into user_roles (user_id, role, status) values
  ('9f400000-0000-4000-8000-000000000001', 'admin', 'approved');

-- the customer and the address the orders go to
insert into auth.users (id) values ('9f400000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete) values
  ('9f400000-0000-4000-8000-000000000002', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('9f4a0000-0000-4000-8000-000000000001', '9f400000-0000-4000-8000-000000000002',
   'Dispatch street', '01000000041', ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'));

-- a platform-rider vendor, open around the clock so place_order does not refuse
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('9f4b0000-0000-4000-8000-000000000001', 'restaurant', 'dispatch-vendor',
   '{"en": "Dispatch Grill", "ar": "مشويات الديسباتش"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, is_active, location) values
  ('9f4c0000-0000-4000-8000-000000000001', '9f4b0000-0000-4000-8000-000000000001',
   'Main', true, ST_GeogFromText('SRID=4326;POINT(33.82 31.14)'));
insert into branch_hours (branch_id, weekday, opens, closes)
  select '9f4c0000-0000-4000-8000-000000000001', d, time '00:00', time '23:59'
    from generate_series(0, 6) d;
insert into items (id, vendor_id, name, is_available) values
  ('9f4d0000-0000-4000-8000-000000000001', '9f4b0000-0000-4000-8000-000000000001',
   '{"en": "Kebab", "ar": "كباب"}', true);
insert into item_variants (id, item_id, label, price) values
  ('9f4e0000-0000-4000-8000-000000000001', '9f4d0000-0000-4000-8000-000000000001',
   '{"en": "One"}', 9000);

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';

select set_config('request.jwt.claims',
  '{"sub":"9f400000-0000-4000-8000-000000000002"}', false);

do $$
declare
  v_line jsonb := '[{"variant_id":"9f4e0000-0000-4000-8000-000000000001","quantity":1}]'::jsonb;
  v_placed uuid := place_order('9f4a0000-0000-4000-8000-000000000001', v_line);
  v_accepted uuid := place_order('9f4a0000-0000-4000-8000-000000000001', v_line);
  v_ready uuid := place_order('9f4a0000-0000-4000-8000-000000000001', v_line);
  v_ready_part uuid;
  v_waiting jsonb;
  v_before jsonb;
  v_after jsonb;
begin
  -- the vendor has taken one and is cooking it, packed another, and has not
  -- touched the third: one part at each of the three states before ready
  update order_parts set status_code = 'accepted' where order_id = v_accepted;
  update order_parts set status_code = 'ready' where order_id = v_ready;
  select id into v_ready_part from order_parts where order_id = v_ready;

  -- the order was placed forty minutes ago and packed five minutes ago: the wait
  -- a dispatcher reads must be the five, not the forty
  update order_parts set created_at = now() - interval '40 minutes' where order_id = v_ready;
  insert into order_events (order_id, part_id, status_code, actor_role, at) values
    (v_ready, v_ready_part, 'ready', 'vendor_staff', now() - interval '5 minutes');

  perform set_config('request.jwt.claims',
    '{"sub":"9f400000-0000-4000-8000-000000000001"}', true);
  v_waiting := admin_dispatch_gaps('7d') -> 'unassigned';

  perform t_assert(
    (select count(*) from jsonb_array_elements(v_waiting) e
      where (e ->> 'part_id')::uuid = v_ready_part) = 1,
    'a ready part with no rider is waiting for a rider');
  -- the counts are this test's own orders: the project holds other waiting parts
  perform t_assert(
    (select count(*) from jsonb_array_elements(v_waiting) e
      where (e ->> 'part_id')::uuid in (select id from order_parts
                                         where order_id in (v_placed, v_accepted, v_ready))
        and e ->> 'status' in ('placed', 'accepted')) = 0,
    'a placed or accepted part is not waiting for a rider: the vendor still has it');
  perform t_assert(
    (select count(*) from jsonb_array_elements(v_waiting) e
      where (e ->> 'part_id')::uuid in (select id from order_parts
                                         where order_id in (v_placed, v_accepted, v_ready))) = 1,
    'the waiting count follows the rule: one ready part, one row');
  perform t_assert(
    (select (e ->> 'age_min')::numeric between 4 and 6
       from jsonb_array_elements(v_waiting) e
      where (e ->> 'part_id')::uuid = v_ready_part),
    'the wait is counted from the moment the part was packed, not from when the order was placed');

  -- a part that went ready with no ready event: it still needs a rider, so it
  -- stays in the list, but nobody can say how long it has waited. The list shows
  -- it with no figure, and the chart does not plot a figure it does not have.
  v_before := admin_dispatch_gaps('7d');
  update order_parts set status_code = 'ready' where order_id = v_accepted;
  v_after := admin_dispatch_gaps('7d');
  perform t_assert(
    (select (e ->> 'age_min') is null
       from jsonb_array_elements(v_after -> 'unassigned') e
      where (e ->> 'part_id')::uuid = (select id from order_parts where order_id = v_accepted)),
    'a ready part with no ready event is listed, and its wait is unknown rather than made up');
  perform t_assert(
    (select coalesce(sum((h ->> 'unassigned')::int), 0)
       from jsonb_array_elements(v_after -> 'by_hour') h)
    = (select coalesce(sum((h ->> 'unassigned')::int), 0)
         from jsonb_array_elements(v_before -> 'by_hour') h),
    'the chart counts only the waits it can measure: an unknown wait is a gap, not a bucket');

  -- the third part is ready too, but it was created eight days ago: the figure
  -- sits under a 7-day window and must not count it
  update order_parts set created_at = now() - interval '8 days' where order_id = v_placed;
  update order_parts set status_code = 'ready' where order_id = v_placed;
  perform t_assert(
    (select count(*) from jsonb_array_elements(admin_dispatch_gaps('7d') -> 'unassigned') e
      where (e ->> 'part_id')::uuid = (select id from order_parts where order_id = v_placed)) = 0,
    'a ready part created before the window is not counted inside it');
  perform t_assert(
    (select count(*) from jsonb_array_elements(admin_dispatch_gaps('30d') -> 'unassigned') e
      where (e ->> 'part_id')::uuid = (select id from order_parts where order_id = v_placed)) = 1,
    'the same part is counted once the window reaches back to it');
end $$;

rollback;
