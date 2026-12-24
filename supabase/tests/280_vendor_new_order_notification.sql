-- 0280: the shop's own dashboard notification for a new order.
-- One row per vendor_staff member when the part becomes visible to the shop,
-- none for a part held for Ali until the hold is released, and read state per
-- person: one person marking theirs seen never clears the other's badge.
-- Rolls back. Fixed ids used by no other test; helper dropped at the end.
--
-- Order codes come from order_code(), which 0134 turned into the order's own
-- sequential number (MK-000362), not the id prefix 0050 started with. The test
-- asks the function for the expected code instead of writing one down.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd2a0000-0000-4000-8000-000000000001'),
  ('fd2a0000-0000-4000-8000-000000000002'),
  ('fd2a0000-0000-4000-8000-000000000003'),
  ('fd2a0000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd2a0000-0000-4000-8000-000000000001', 'google', true, 'T80 Staff A', '01000000801'),
  ('fd2a0000-0000-4000-8000-000000000002', 'google', true, 'T80 Staff B', '01000000802'),
  ('fd2a0000-0000-4000-8000-000000000003', 'google', true, 'T80 Customer', '01000000803'),
  ('fd2a0000-0000-4000-8000-000000000004', 'google', true, 'T80 Other Shop', '01000000804');
insert into vendors (id, type_code, slug, name, status) values
  ('fd2b0000-0000-4000-8000-00000000000a', 'restaurant', 't80-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fd2b0000-0000-4000-8000-00000000000b', 'restaurant', 't80-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd2c0000-0000-4000-8000-00000000000a', 'fd2b0000-0000-4000-8000-00000000000a', 'main', 20),
  ('fd2c0000-0000-4000-8000-00000000000b', 'fd2b0000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fd2b0000-0000-4000-8000-00000000000a', 'fd2a0000-0000-4000-8000-000000000001', 'owner'),
  ('fd2b0000-0000-4000-8000-00000000000a', 'fd2a0000-0000-4000-8000-000000000002', 'staff'),
  ('fd2b0000-0000-4000-8000-00000000000b', 'fd2a0000-0000-4000-8000-000000000004', 'owner');
-- one order the shop sees, and one waiting on Ali's confirmation call (Q27)
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fd2d0000-0000-4000-8000-000000000001', 'fd2a0000-0000-4000-8000-000000000003', 'St 80', '01099999980', false),
  ('fd2f1100-0000-4000-8000-000000000001', 'fd2a0000-0000-4000-8000-000000000003', 'St 81', '01099999981', true);

-- the code each order carries, read once while the owner still may call
-- order_code (0134 revoked it from every app role), then handed to the
-- assertions that run as the vendor
create temporary table t280_codes (part_id uuid primary key, code text);
grant select on t280_codes to authenticated;

create or replace function t_fails_280(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_280(text, text) to authenticated;

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code, status_code, items_total, prep_time_min) values
  ('fd2e0000-0000-4000-8000-000000000001', 'fd2d0000-0000-4000-8000-000000000001', 'fd2b0000-0000-4000-8000-00000000000a', 'fd2c0000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 7500, 20),
  ('fd2e0000-0000-4000-8000-000000000002', 'fd2f1100-0000-4000-8000-000000000001', 'fd2b0000-0000-4000-8000-00000000000a', 'fd2c0000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 3000, 20);
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('fd2e0000-0000-4000-8000-000000000001', '{"ar": "كشري", "en": "Koshary"}', 2, 2500, 5000),
  ('fd2e0000-0000-4000-8000-000000000001', '{"ar": "سلطة", "en": "Salad"}', 1, 2500, 2500),
  ('fd2e0000-0000-4000-8000-000000000002', '{"ar": "عصير", "en": "Juice"}', 1, 3000, 3000);

insert into t280_codes
select p.id, order_code(p.order_id) from order_parts p
 where p.id in ('fd2e0000-0000-4000-8000-000000000001', 'fd2e0000-0000-4000-8000-000000000002');

select t_assert(
  (select count(*) from notifications where type = 'vendor_new_order'
     and part_id = 'fd2e0000-0000-4000-8000-000000000001') = 2,
  'both members of the shop get one row for a part they can see');
select t_assert(
  (select count(*) from notifications where type = 'vendor_new_order'
     and part_id = 'fd2e0000-0000-4000-8000-000000000002') = 0,
  'a held part is announced to nobody');
select t_assert(
  (select bool_and(delivery_state = 'sent' and sent_at is not null)
     from notifications where type = 'vendor_new_order'),
  'the dashboard is the channel, so no row is left for the push sender');
-- the code is compared through order_code() itself, so the expectation cannot
-- drift from the function; the message names what the rows actually carry
select t_assert(
  (select bool_and(text_key = 'vendor.new_order'
                   and params ->> 'order_code' = order_code('fd2d0000-0000-4000-8000-000000000001'))
     from notifications where part_id = 'fd2e0000-0000-4000-8000-000000000001'),
  'the row carries the order code the shop reads out, and no translated sentence; it carries '
    || coalesce((select string_agg(distinct text_key || ' / ' || coalesce(params ->> 'order_code', 'null'), ', ')
                   from notifications where part_id = 'fd2e0000-0000-4000-8000-000000000001'), 'nothing'));

-- Ali makes the call, the hold goes: now the shop can see it, so now it hears
update orders set call_confirmed_at = now() where id = 'fd2f1100-0000-4000-8000-000000000001';
select t_assert(
  (select count(*) from notifications where type = 'vendor_new_order'
     and part_id = 'fd2e0000-0000-4000-8000-000000000002') = 2,
  'releasing the hold announces it to both members');

-- the same part crossing the line again must not announce it a second time
update orders set call_confirmed_at = null where id = 'fd2f1100-0000-4000-8000-000000000001';
update orders set call_confirmed_at = now() where id = 'fd2f1100-0000-4000-8000-000000000001';
select t_assert(
  (select count(*) from notifications where type = 'vendor_new_order'
     and part_id = 'fd2e0000-0000-4000-8000-000000000002') = 2,
  'a part is announced once, never twice');

-- the shop's own read
select t_as_authenticated('fd2a0000-0000-4000-8000-000000000001');
select t_assert(
  (vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') ->> 'unread')::int = 2,
  'the owner has two unread');
select t_assert(
  jsonb_array_length(vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') -> 'items') = 2,
  'and the list holds both orders');
-- both orders are in the list, each read by the code the shop knows and
-- carrying its own item count. Which one is first is not asserted: the two rows
-- are written in one transaction, so they share a timestamp and the order
-- between them is the id tiebreak, not a fact about the shop. Each assertion
-- prints what the list actually holds, so a failure says which part is wrong.
select t_assert(
  exists (select 1 from jsonb_array_elements(
                   vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') -> 'items') i
           where i ->> 'part_id' = 'fd2e0000-0000-4000-8000-000000000001'
             and i ->> 'order_code' = (select code from t280_codes
                                        where part_id = 'fd2e0000-0000-4000-8000-000000000001')
             and (i ->> 'item_count')::int = 3),
  'the first order is in the list under its own code with its three items; the list holds '
    || coalesce((select string_agg(i ->> 'order_code' || ':' || coalesce(i ->> 'item_count', 'null'), ', ')
                   from jsonb_array_elements(
                          vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') -> 'items') i),
                'nothing'));
select t_assert(
  exists (select 1 from jsonb_array_elements(
                   vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') -> 'items') i
           where i ->> 'part_id' = 'fd2e0000-0000-4000-8000-000000000002'
             and i ->> 'order_code' = (select code from t280_codes
                                        where part_id = 'fd2e0000-0000-4000-8000-000000000002')
             and (i ->> 'item_count')::int = 1),
  'the second order is in the list under its own code with its one item');

-- another shop, and a customer, are refused
select t_as_authenticated('fd2a0000-0000-4000-8000-000000000004');
select t_assert(t_fails_280($q$select vendor_notifications('fd2c0000-0000-4000-8000-00000000000a')$q$, 'P0001'),
  'another shop cannot read this branch');
select t_as_authenticated('fd2a0000-0000-4000-8000-000000000003');
select t_assert(t_fails_280($q$select vendor_notifications('fd2c0000-0000-4000-8000-00000000000a')$q$, 'P0001'),
  'a customer cannot read a branch');

-- seen is per person: the owner reads his, the second member keeps his badge
select t_as_authenticated('fd2a0000-0000-4000-8000-000000000001');
select t_assert(mark_vendor_notifications_read(array(
  select id from notifications where user_id = 'fd2a0000-0000-4000-8000-000000000001'
    and type = 'vendor_new_order')) = 2,
  'the owner marks his two seen');
select t_assert(
  (vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') ->> 'unread')::int = 0,
  'his badge is clear');
select t_assert(
  jsonb_array_length(vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') -> 'items') = 2,
  'and the list still shows what came in, so nothing is lost when the badge clears');

select t_as_authenticated('fd2a0000-0000-4000-8000-000000000002');
select t_assert(
  (vendor_notifications('fd2c0000-0000-4000-8000-00000000000a') ->> 'unread')::int = 2,
  'the other member still has both unread');
select t_assert(mark_vendor_notifications_read(array(
  select id from notifications where user_id = 'fd2a0000-0000-4000-8000-000000000001'
    and type = 'vendor_new_order')) = 0,
  'nobody marks another person rows seen');

-- an anonymous caller can reach neither function
reset role;
select t_assert(not has_function_privilege('anon', 'vendor_notifications(uuid, int)', 'execute'),
  'anon cannot read the feed');
select t_assert(not has_function_privilege('anon', 'mark_vendor_notifications_read(uuid[])', 'execute'),
  'anon cannot mark anything seen');
select t_assert(has_function_privilege('authenticated', 'vendor_notifications(uuid, int)', 'execute'),
  'a signed-in person can read their own feed');
select t_assert((select count(*) from pg_indexes where indexname = 'notifications_vendor_order_idx') = 1,
  'the vendor feed index exists');
select t_assert(exists (select 1 from pg_publication_tables
                         where pubname = 'supabase_realtime' and schemaname = 'public'
                           and tablename = 'notifications'),
  'notifications is published, or the bell never updates live');

reset role;
drop table t280_codes;
drop function t_fails_280(text, text);
rollback;
