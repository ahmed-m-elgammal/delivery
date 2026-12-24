-- 0315 and 0316: a shop can confirm its own orders, and the console sets the flag.
--
-- What this file proves:
--   * with the flag on, a delivery order lands at ready: the same accepted +
--     preparing pair a vendor's Accept tap writes and the same ready its Ready
--     tap writes, written by 'system' with a null actor, so the timeline and the
--     customer's pushes are the ones a real confirmation produces;
--   * the bag is in the pool the moment it is ready, with no rider needed;
--   * with the flag off, nothing changes: the order waits for the shop;
--   * a held order is left for the admin (0198), and moves when the admin releases
--     it - the case the flag exists for; a pickup order is left alone;
--   * a step that stops naming 'system' fails the automatic step, never the
--     customer's order;
--   * admin_edit_vendor writes the flag, records it in the trail, and leaves it
--     alone when a caller does not name it;
--   * admin_vendors_list answers it, so the console can show which shops are on
--     auto;
--   * a vendor owner cannot set it, and the vendor's own taps are unchanged.
--
-- The automatic step is a deferred constraint trigger, so it runs when the
-- placing transaction ends. A test transaction never ends, so this file raises
-- the deferred constraints to immediate: every statement after that point
-- behaves as a committed placement does.
--
-- Self-contained on the fb315 prefix, rolls back, creates no temp tables.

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
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fb315000-0000-4000-8000-000000000001'),
  ('fb315000-0000-4000-8000-000000000002'),
  ('fb315000-0000-4000-8000-000000000003'),
  ('fb315000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete) values
  ('fb315000-0000-4000-8000-000000000001', 'google', true),
  ('fb315000-0000-4000-8000-000000000002', 'google', true),
  ('fb315000-0000-4000-8000-000000000003', 'google', true),
  ('fb315000-0000-4000-8000-000000000004', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fb315000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb315000-0000-4000-8000-000000000003', 'vendor_staff', 'approved'),
  ('fb315000-0000-4000-8000-000000000004', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fb315000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fb315100-0000-4000-8000-000000000001', 'fb315000-0000-4000-8000-000000000001',
   'A street', '01031500001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
-- A: on auto. B: off at the start, and the shop the console turns on later.
-- C: off, the shop that works the dashboard itself.
insert into vendors (id, type_code, slug, name, status, delivery_mode, supports_pickup, auto_confirm) values
  ('fb315200-0000-4000-8000-00000000000a', 'restaurant', 'fb315-a', '{"en": "A"}', 'active', 'platform_riders', true, true),
  ('fb315200-0000-4000-8000-00000000000b', 'restaurant', 'fb315-b', '{"en": "B"}', 'active', 'platform_riders', false, false),
  ('fb315200-0000-4000-8000-00000000000c', 'restaurant', 'fb315-c', '{"en": "C"}', 'active', 'platform_riders', false, false);
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb315300-0000-4000-8000-00000000000a', 'fb315200-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0223150000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20),
  ('fb315300-0000-4000-8000-00000000000b', 'fb315200-0000-4000-8000-00000000000b',
   'main', 'Near St', array['0223150001'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20),
  ('fb315300-0000-4000-8000-00000000000c', 'fb315200-0000-4000-8000-00000000000c',
   'main', 'Near St', array['0223150002'], ST_GeogFromText('SRID=4326;POINT(31.24 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb315300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb315300-0000-4000-8000-00000000000b', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb315300-0000-4000-8000-00000000000c', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fb315200-0000-4000-8000-00000000000a', 'fb315000-0000-4000-8000-000000000003'),
  ('fb315200-0000-4000-8000-00000000000b', 'fb315000-0000-4000-8000-000000000003'),
  ('fb315200-0000-4000-8000-00000000000c', 'fb315000-0000-4000-8000-000000000003');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb315400-0000-4000-8000-000000000001', 'fb315200-0000-4000-8000-00000000000a', '{"ar": "أ"}', true),
  ('fb315400-0000-4000-8000-000000000002', 'fb315200-0000-4000-8000-00000000000b', '{"ar": "ب"}', true),
  ('fb315400-0000-4000-8000-000000000003', 'fb315200-0000-4000-8000-00000000000c', '{"ar": "ج"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fb315500-0000-4000-8000-000000000001', 'fb315400-0000-4000-8000-000000000001', '{}', 5000),
  ('fb315500-0000-4000-8000-000000000002', 'fb315400-0000-4000-8000-000000000002', '{}', 5000),
  ('fb315500-0000-4000-8000-000000000003', 'fb315400-0000-4000-8000-000000000003', '{}', 5000);

create temp table o315 (label text primary key, id uuid, part uuid);
grant all on o315 to authenticated;

-- The automatic step is a deferred constraint trigger, so in production it runs
-- when the placing transaction commits. A test transaction never commits, so each
-- placement below is followed by `set constraints all immediate`, which fires the
-- queued trigger at that point - after place_order has finished, exactly as a
-- commit does - and then puts it back to deferred for the next placement.

-- ---------------------------------------------------------------------------
-- the flag on: the order confirms itself and is ready at once
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb315000-0000-4000-8000-000000000001');
insert into o315 (label, id) select 'auto', place_order('fb315100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb315500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o315 o set part = p.id from order_parts p where p.order_id = o.id;
set constraints all immediate;
set constraints all deferred;

select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'auto')) = 'ready',
  'an order of a shop on auto is ready the moment it is placed');
select t_assert((select p.ready_at is not null from order_parts p where p.id = (select part from o315 where label = 'auto')),
  'and it carries the time it went ready');
select t_assert((select string_agg(e.status_code, ',' order by e.id)
                   from order_events e where e.part_id = (select part from o315 where label = 'auto')) = 'placed,accepted,preparing,ready',
  'the four steps are on the timeline, in the order a shop would have moved them');
select t_assert((select count(*) from order_events e
                  where e.part_id = (select part from o315 where label = 'auto')
                    and e.status_code in ('accepted', 'preparing', 'ready')
                    and e.actor_role = 'system' and e.actor_id is null
                    and e.meta ->> 'source' = 'auto_confirm') = 3,
  'the automatic steps say they were the system, with the source on the event');
select t_assert(part_waiting_for_rider('delivery', 'platform_riders',
                  (select p.status_code from order_parts p where p.id = (select part from o315 where label = 'auto')),
                  null, false),
  'a ready bag with no rider is exactly what the pool is for');
select t_assert((select count(*) from notifications
                  where user_id = 'fb315000-0000-4000-8000-000000000001'
                    and order_id = (select id from o315 where label = 'auto')
                    and status_code = 'ready') = 1,
  'the customer is told it is ready, as they are for a real confirmation');
select t_assert((select count(*) from notifications
                  where user_id = 'fb315000-0000-4000-8000-000000000001'
                    and order_id = (select id from o315 where label = 'auto')) = 1,
  'and told once: the two steps nobody took say nothing (0317)');

-- ---------------------------------------------------------------------------
-- the flag off: nothing changes
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb315000-0000-4000-8000-000000000001');
insert into o315 (label, id) select 'manual', place_order('fb315100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb315500-0000-4000-8000-000000000003", "quantity": 1}]'::jsonb);
reset role;
update o315 o set part = p.id from order_parts p where p.order_id = o.id;
set constraints all immediate;
set constraints all deferred;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'manual')) = 'placed',
  'an order of a shop with the flag off waits for the shop, exactly as before');

-- ---------------------------------------------------------------------------
-- a held order is the admin's, and a pickup order is the customer's
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb315000-0000-4000-8000-000000000001');
insert into o315 (label, id) select 'held', place_order('fb315100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb315500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o315 (label, id) select 'pickup', place_order(null,
  '[{"variant_id": "fb315500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb, null, 'pickup');
reset role;
update o315 o set part = p.id from order_parts p where p.order_id = o.id;

-- the hold lands before the placing transaction ends, which is when the
-- automatic step reads the part
update orders set needs_confirmation_call = true where id = (select id from o315 where label = 'held');
set constraints all immediate;
set constraints all deferred;
select t_assert((select p.is_held from order_parts p where p.id = (select part from o315 where label = 'held')),
  'the held order is still held');
select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'held')) = 'placed',
  'a held order of an auto shop is not moved: the hold is the admin''s decision (0198)');
select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'pickup')) = 'placed',
  'a pickup order is not moved: ready_for_pickup would call the customer to food that is not made');

-- ---------------------------------------------------------------------------
-- the release (0198) moves it, which is the case the flag exists for
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb315000-0000-4000-8000-000000000004');
select admin_confirm_order((select id from o315 where label = 'held'));
reset role;
set constraints all immediate;
set constraints all deferred;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'held')) = 'ready',
  'an order released from a hold at a shop on auto is confirmed and ready, not left at placed');
select t_assert((select count(*) from order_events e
                  where e.part_id = (select part from o315 where label = 'held')
                    and e.status_code in ('accepted', 'preparing', 'ready')
                    and e.actor_role = 'system' and e.actor_id is null) = 3,
  'through the same three steps and the same actor as an order that was never held');

-- ---------------------------------------------------------------------------
-- a status step that stops naming 'system' fails the flag, never the order
-- ---------------------------------------------------------------------------
update status_steps set set_by_roles = array_remove(set_by_roles, 'system')
 where code = 'accepted';
select t_as_authenticated('fb315000-0000-4000-8000-000000000001');
insert into o315 (label, id) select 'broken', place_order('fb315100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb315500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o315 o set part = p.id from order_parts p where p.order_id = o.id;
set constraints all immediate;
set constraints all deferred;
select t_assert((select count(*) from orders where id = (select id from o315 where label = 'broken')) = 1,
  'the order is placed even when the automatic step cannot run');
select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'broken')) = 'placed',
  'and it waits for the shop, which is what it did before the flag');
select t_assert((select count(*) from audit_log
                  where action = 'auto_confirm_failed'
                    and row_id = (select part from o315 where label = 'broken')::text) = 1,
  'the failure is on the trail, and the order was placed anyway');
update status_steps set set_by_roles = array_append(set_by_roles, 'system')
 where code = 'accepted' and not ('system' = any (set_by_roles));

-- ---------------------------------------------------------------------------
-- the console writes the flag (0316)
-- ---------------------------------------------------------------------------
create or replace function t_fails_315(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_315(text, text) to authenticated;

select t_as_authenticated('fb315000-0000-4000-8000-000000000003');
select t_assert(t_fails_315($q$select admin_edit_vendor('fb315200-0000-4000-8000-00000000000a',
    '{"ar": "أ", "en": "A"}', 'restaurant', 'platform_riders', false)$q$, '42501'),
  'a vendor owner cannot set the flag');
reset role;
select t_assert((select auto_confirm from vendors where id = 'fb315200-0000-4000-8000-00000000000a'),
  'and the refused call changed nothing');

select t_as_authenticated('fb315000-0000-4000-8000-000000000004');
select admin_edit_vendor('fb315200-0000-4000-8000-00000000000b',
  '{"ar": "ب", "en": "B"}', 'restaurant', 'platform_riders', true);
reset role;
select t_assert((select auto_confirm from vendors where id = 'fb315200-0000-4000-8000-00000000000b'),
  'the edit screen turns the flag on');
select t_assert((select diff ->> 'auto_confirm' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb315200-0000-4000-8000-00000000000b') = 'true',
  'the trail says the flag became true');
select t_assert((select diff ->> 'old_auto_confirm' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb315200-0000-4000-8000-00000000000b') = 'false',
  'and that it was false before');

-- a caller that does not name the flag cannot clear it
select t_as_authenticated('fb315000-0000-4000-8000-000000000004');
select admin_edit_vendor('fb315200-0000-4000-8000-00000000000b',
  '{"ar": "ب", "en": "B"}', 'restaurant', 'platform_riders');
reset role;
select t_assert((select auto_confirm from vendors where id = 'fb315200-0000-4000-8000-00000000000b'),
  'an edit that does not name the flag leaves it on');

-- the list answers it, so the console can show which shops are on auto
select t_as_authenticated('fb315000-0000-4000-8000-000000000004');
select t_assert((select (v ->> 'auto_confirm')::boolean from jsonb_array_elements(admin_vendors_list()) v
                  where v ->> 'id' = 'fb315200-0000-4000-8000-00000000000b'),
  'the vendor list says the shop is on auto');
select t_assert((select (v ->> 'auto_confirm')::boolean from jsonb_array_elements(admin_vendors_list()) v
                  where v ->> 'id' = 'fb315200-0000-4000-8000-00000000000c') is false,
  'and says the shop that is not on auto is not');
reset role;

-- ---------------------------------------------------------------------------
-- the vendor's own taps are unchanged: same events, same actor, no source
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb315000-0000-4000-8000-000000000003');
select vendor_order_action((select part from o315 where label = 'manual'), 'accept');
select vendor_order_action((select part from o315 where label = 'manual'), 'ready');
reset role;
select t_assert((select string_agg(e.status_code, ',' order by e.id) from order_events e
                  where e.part_id = (select part from o315 where label = 'manual')) = 'placed,accepted,preparing,ready',
  'a vendor tap still writes the same steps');
select t_assert((select count(*) from order_events e
                  where e.part_id = (select part from o315 where label = 'manual')
                    and e.status_code in ('accepted', 'preparing', 'ready')
                    and e.actor_role = 'vendor_staff'
                    and e.actor_id = 'fb315000-0000-4000-8000-000000000003'
                    and e.meta is null) = 3,
  'and still says the shop did it, with nothing added to the event');
select t_assert((select p.status_code from order_parts p where p.id = (select part from o315 where label = 'manual')) = 'ready',
  'the vendor tap still ends at ready');

drop function t_fails_315(text, text);

rollback;
