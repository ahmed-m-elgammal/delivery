-- 0057: the busy switch. Who may set it, what it writes, the one definition
-- of busy right now, the customer card reading it, and the refusal a busy
-- vendor gets when someone tries to place an order.
-- Runs as the authenticated role for the calls, the owner for the fixtures.
-- Rolls back. Ids no other test uses.
-- the single-session runner can hand this file the role the previous test
-- left set; this test needs the owner for its fixtures.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd600000-0000-4000-8000-000000000001'),
  ('fd600000-0000-4000-8000-000000000002'),
  ('fd600000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd600000-0000-4000-8000-000000000001', 'google', true, 'Busy vendor A staff', '01000000021'),
  ('fd600000-0000-4000-8000-000000000002', 'google', true, 'Busy vendor B staff', '01000000022'),
  ('fd600000-0000-4000-8000-000000000003', 'google', true, 'Busy customer', '01000000023');
insert into vendors (id, type_code, slug, name, status) values
  ('fd610000-0000-4000-8000-00000000000a', 'restaurant', 'busy-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fd610000-0000-4000-8000-00000000000b', 'restaurant', 'busy-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd620000-0000-4000-8000-00000000000a', 'fd610000-0000-4000-8000-00000000000a', 'main', 20),
  ('fd620000-0000-4000-8000-00000000000b', 'fd610000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fd610000-0000-4000-8000-00000000000a', 'fd600000-0000-4000-8000-000000000001', 'owner'),
  ('fd610000-0000-4000-8000-00000000000b', 'fd600000-0000-4000-8000-000000000002', 'owner');
-- one open branch for A, so the customer card can read the vendor
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd620000-0000-4000-8000-00000000000a', n, '00:00', '23:59'
    from generate_series(0, 6) n;
insert into orders (id, customer_id, address_line, address_phone) values
  ('fd630000-0000-4000-8000-000000000001', 'fd600000-0000-4000-8000-000000000003', 'Busy St', '01099999981');

-- returns the error message of a failing statement, 'ok' when it goes through
create or replace function t_vbusy_051(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_vbusy_051(text) to authenticated;

-- a part insert is how place_order creates an order part: the guard lives here
-- security definer: a vendor staff session has no insert policy on order_parts,
-- and the guard under test is a trigger, so the insert must get past RLS to
-- reach it. The refusal being tested is the trigger's, not a policy's.
create or replace function t_busy_part_051(p_id uuid, p_vendor uuid, p_fulfilment text)
returns text language plpgsql security definer as $f$
begin
  insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                           status_code, items_total)
  values (p_id, 'fd630000-0000-4000-8000-000000000001', p_vendor,
          case p_vendor when 'fd610000-0000-4000-8000-00000000000a'
                        then 'fd620000-0000-4000-8000-00000000000a'::uuid
                        else 'fd620000-0000-4000-8000-00000000000b'::uuid end,
          p_fulfilment,
          case p_fulfilment when 'pickup' then 'pickup' else 'delivery_platform' end,
          'placed', 1000);
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_busy_part_051(uuid, uuid, text) to authenticated;

-- the switch is not callable by a client and not by anon
select t_assert(not has_function_privilege('authenticated', 'vendor_is_busy(uuid, timestamptz)', 'execute'),
  'vendor_is_busy answers for any vendor id, so no client may call it');
select t_assert(not has_function_privilege('anon', 'vendor_set_busy(uuid, boolean, integer)', 'execute'),
  'anon cannot set a pause');
select t_assert(not has_function_privilege('anon', 'vendor_busy(uuid)', 'execute'),
  'anon cannot read a pause');
select t_assert(has_function_privilege('authenticated', 'vendor_set_busy(uuid, boolean, integer)', 'execute'),
  'a signed-in vendor session can set a pause');
select t_assert(exists (select 1 from pg_trigger where tgname = 'order_parts_busy_guard'),
  'the busy guard is on order_parts');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd600000-0000-4000-8000-000000000001"}', false);

-- nothing is busy to start with
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'is_busy')::boolean = false,
  'a vendor starts not busy');
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'busy_until') is null,
  'no pause, no end time');

-- a 30 minute pause
create temp table vb_pause as
  select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true, 30) as c;
grant all on vb_pause to authenticated;
select t_assert((select (c ->> 'is_busy')::boolean from vb_pause), 'the pause reports busy');
select t_assert((select (c ->> 'busy_until')::timestamptz from vb_pause) between now() + interval '25 min'
  and now() + interval '35 min', 'a 30 minute pause ends in about 30 minutes');
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'is_busy')::boolean,
  'the dashboard reads the pause back');
select t_assert((select is_busy from vendors where id = 'fd610000-0000-4000-8000-00000000000a'),
  'the flag the customer cards read is set');
select t_assert((select count(*) from catalog_vendor_cards('fd610000-0000-4000-8000-00000000000a')
  where is_busy) = 1, 'the customer card says busy');

-- a busy vendor takes no new order, delivery or pickup
select t_assert(t_busy_part_051('fd640000-0000-4000-8000-000000000001',
  'fd610000-0000-4000-8000-00000000000a', 'delivery') = 'place_order:vendor_busy',
  'a delivery part for a busy vendor is refused');
select t_assert(t_busy_part_051('fd640000-0000-4000-8000-000000000002',
  'fd610000-0000-4000-8000-00000000000a', 'pickup') = 'place_order:vendor_busy',
  'a pickup part is refused too');
select t_assert(t_busy_part_051('fd640000-0000-4000-8000-000000000003',
  'fd610000-0000-4000-8000-00000000000b', 'delivery') = 'ok',
  'another vendor is not affected');

-- a pause with an end time ends by itself: no browser has to stay open
reset role;
update vendors set busy_until = now() - interval '1 minute'
 where id = 'fd610000-0000-4000-8000-00000000000a';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd600000-0000-4000-8000-000000000001"}', false);
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'is_busy')::boolean = false,
  'an expired pause reads as not busy');
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'busy_until') is null,
  'an expired pause reports no end time');
select t_assert((select count(*) from catalog_vendor_cards('fd610000-0000-4000-8000-00000000000a')
  where is_busy) = 0, 'the customer card stops saying busy when the pause ran out');
select t_assert(t_busy_part_051('fd640000-0000-4000-8000-000000000004',
  'fd610000-0000-4000-8000-00000000000a', 'delivery') = 'ok',
  'an order goes through once the pause ran out');
reset role;
select t_assert((select is_busy from vendors where id = 'fd610000-0000-4000-8000-00000000000a'),
  'the stored flag is left for vendor_is_busy to interpret, not rewritten by a read');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd600000-0000-4000-8000-000000000001"}', false);

-- resume clears the flag and the end time
create temp table vb_resume as
  select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', false) as c;
grant all on vb_resume to authenticated;
select t_assert((select (c ->> 'is_busy')::boolean from vb_resume) = false, 'resume clears the pause');
reset role;
select t_assert((select busy_until is null from vendors where id = 'fd610000-0000-4000-8000-00000000000a'),
  'resume clears the end time too');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd600000-0000-4000-8000-000000000001"}', false);

-- a pause with no end time lasts until someone resumes it
select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true);
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'is_busy')::boolean,
  'an open-ended pause is busy');
select t_assert((vendor_busy('fd610000-0000-4000-8000-00000000000a') ->> 'busy_until') is null,
  'an open-ended pause has no end time');
select t_assert(t_busy_part_051('fd640000-0000-4000-8000-000000000005',
  'fd610000-0000-4000-8000-00000000000a', 'delivery') = 'place_order:vendor_busy',
  'an open-ended pause refuses orders until it is resumed');
select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', false);

-- a pause is minutes, and it is the vendor's own to set
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true, 0)$q$)
  = 'vendor_order:invalid_pause', 'a pause of zero minutes is refused');
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true, 1441)$q$)
  = 'vendor_order:invalid_pause', 'a pause over a day is refused');
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true, -5)$q$)
  = 'vendor_order:invalid_pause', 'a negative pause is refused');
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-0000000000ff', true)$q$)
  = 'vendor_order:not_your_order', 'an unknown vendor answers like a foreign one');

-- vendor B's staff cannot pause vendor A, and a customer cannot pause anyone
select set_config('request.jwt.claims', '{"sub":"fd600000-0000-4000-8000-000000000002"}', false);
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true)$q$)
  = 'vendor_order:not_your_order', 'another vendor''s staff cannot pause vendor A');
select t_assert(t_vbusy_051($q$select vendor_busy('fd610000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_order:not_your_order', 'another vendor''s staff cannot read vendor A''s pause');
select set_config('request.jwt.claims', '{"sub":"fd600000-0000-4000-8000-000000000003"}', false);
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true)$q$)
  = 'vendor_order:not_your_order', 'a customer cannot pause a vendor');

-- a session with no claims is refused, not silently allowed
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_vbusy_051($q$select vendor_set_busy('fd610000-0000-4000-8000-00000000000a', true)$q$)
  = 'vendor_order:not_signed_in', 'a call with no user is refused');

reset role;
drop table vb_pause, vb_resume;
rollback;
