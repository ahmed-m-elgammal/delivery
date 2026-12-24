-- 0047: device tokens, one notification per order status change, and the
-- hand-off to the send-push function.
--
-- pg_net is not in the scratch database, so a stand-in net.http_post records
-- each call. It has the same name and argument types as the real one, which is
-- what the dispatch trigger looks for. Where the real pg_net is installed the
-- test reads its request queue instead. Everything rolls back at the end.
reset role;
begin;
-- the shared test project holds the deployed send-push URL; this test starts from the seeded no-URL state (rolled back with the rest)
update settings set value = 'null'::jsonb where key = 'push_function_url';
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb470000-0000-4000-8000-000000000001'),
  ('fb470000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, phone) values
  ('fb470000-0000-4000-8000-000000000001', 'google', true, '01000000021'),
  ('fb470000-0000-4000-8000-000000000002', 'google', true, '01000000022');
insert into vendors (id, type_code, slug, name, status) values
  ('fb471000-0000-4000-8000-00000000000a', 'restaurant', 'push-a', '{"ar": "أ", "en": "A"}', 'active');

create or replace function t_push(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_push(text) to authenticated;

-- Where the real pg_net is installed (marketak-test, since 0073) its schema
-- belongs to another role, so it cannot be stubbed or replaced here. Then the
-- test reads pg_net's own request queue; the row is uncommitted, so the real
-- worker never sends it. With no pg_net the stand-in below records the calls.
-- Either way the test reads them through t_calls_040.
do $do$
begin
  if to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then
    create schema net;
    create table net.calls (url text, body jsonb);
    create function net.http_post(url text, body jsonb default '{}', params jsonb default '{}',
                                  headers jsonb default '{}', timeout_milliseconds integer default 5000)
    returns bigint language plpgsql as $f$
    begin
      insert into net.calls values (url, body);
      return 1;
    end $f$;
    create view t_calls_040 as select url, body from net.calls;
  else
    create view t_calls_040 as
      select url, convert_from(body, 'UTF8')::jsonb as body
        from net.http_request_queue
       where url like 'https://example.invalid/%';
  end if;
end;
$do$;

-- an order with one platform-delivery part, placed by customer 1
insert into orders (id, customer_id) values
  ('fb473000-0000-4000-8000-000000000020', 'fb470000-0000-4000-8000-000000000001');
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('fb473000-0000-4000-8000-000000000021', 'fb473000-0000-4000-8000-000000000020',
   'fb471000-0000-4000-8000-00000000000a', 'delivery_platform');

-- token registration
select t_assert(
  t_push($q$select register_device_token('tok-1', 'android')$q$) like '%not signed in%',
  'a guest cannot register a token');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb470000-0000-4000-8000-000000000001"}', false);
select t_assert(t_push($q$select register_device_token('tok-1', 'android')$q$) = 'ok',
  'a customer registers a token');
select t_assert(t_push($q$select register_device_token('tok-1', 'ios')$q$) = 'ok',
  'registering the same token again is fine');
select t_assert((select count(*) from device_tokens where fcm_token = 'tok-1') = 1,
  'one row per token');
select t_assert((select platform from device_tokens where fcm_token = 'tok-1') = 'ios',
  'the platform follows the latest registration');

-- the same phone, another account: the token moves, it is never shared
select set_config('request.jwt.claims', '{"sub":"fb470000-0000-4000-8000-000000000002"}', false);
select t_assert(t_push($q$select register_device_token('tok-1', 'ios')$q$) = 'ok',
  'the next account on the phone registers the same token');
select t_assert((select user_id from device_tokens where fcm_token = 'tok-1')
                = 'fb470000-0000-4000-8000-000000000002',
  'the token now belongs to the new account');
select t_assert(t_push($q$select unregister_device_token('tok-1')$q$) = 'ok', 'sign-out call works');
select t_assert((select count(*) from device_tokens where fcm_token = 'tok-1') = 0,
  'sign-out removes the token');
select set_config('request.jwt.claims', '{"sub":"fb470000-0000-4000-8000-000000000001"}', false);
select t_push($q$select register_device_token('tok-3', 'android')$q$);
select set_config('request.jwt.claims', '{"sub":"fb470000-0000-4000-8000-000000000002"}', false);
select t_push($q$select unregister_device_token('tok-3')$q$);
select t_assert((select count(*) from device_tokens) = 0,
  'RLS hides the other account token, so the delete changes nothing visible');
reset role;
select t_assert((select count(*) from device_tokens where fcm_token = 'tok-3') = 1,
  'another account cannot remove someone else''s token');

-- a status change writes one notification for the customer, pending
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fb473000-0000-4000-8000-000000000020', 'fb473000-0000-4000-8000-000000000021', 'accepted', 'vendor_staff');
select t_assert((select count(*) from notifications
                  where order_id = 'fb473000-0000-4000-8000-000000000020'
                    and type <> 'vendor_new_order') = 1,
  'accepted writes one notification');
select t_assert((select user_id from notifications
                  where order_id = 'fb473000-0000-4000-8000-000000000020')
                = 'fb470000-0000-4000-8000-000000000001',
  'it is addressed to the customer');
select t_assert((select status_code || '|' || text_key || '|' || delivery_state || '|' || type
                   from notifications where order_id = 'fb473000-0000-4000-8000-000000000020'
                     and type <> 'vendor_new_order')
                = 'accepted|status.accepted|pending|order_status',
  'it carries the code and the localization key, no text');

-- the same status again changes nothing, so no second push
update orders set derived_status = derived_status
 where id = 'fb473000-0000-4000-8000-000000000020';
select t_assert((select count(*) from notifications
                  where order_id = 'fb473000-0000-4000-8000-000000000020'
                    and type <> 'vendor_new_order') = 1,
  'an update that changes no status writes nothing');

-- no URL set: nothing is sent and the order still moved
select t_assert((select count(*) from t_calls_040) = 0,
  'without a function URL nothing is sent');

-- URL set: the next change asks the function to deliver exactly that row
update settings set value = '"https://example.invalid/functions/v1/send-push"'::jsonb
 where key = 'push_function_url';
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fb473000-0000-4000-8000-000000000020', 'fb473000-0000-4000-8000-000000000021', 'preparing', 'vendor_staff');
select t_assert((select count(*) from t_calls_040) = 1, 'one call to the function');
select t_assert((select url from t_calls_040) = 'https://example.invalid/functions/v1/send-push',
  'it goes to the configured URL');
select t_assert((select body ->> 'notification_id' from t_calls_040)
                = (select id::text from notifications
                    where order_id = 'fb473000-0000-4000-8000-000000000020'
                      and status_code = 'preparing'),
  'the body names the new notification, nothing else');

-- a step Ali switched off writes no notification
update status_steps set notifies = false where flow_code = 'delivery_platform' and code = 'ready';
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fb473000-0000-4000-8000-000000000020', 'fb473000-0000-4000-8000-000000000021', 'ready', 'vendor_staff');
select t_assert((select count(*) from notifications
                  where order_id = 'fb473000-0000-4000-8000-000000000020' and status_code = 'ready') = 0,
  'notifies = false writes nothing');

-- a failing send never undoes the status change
-- with the stand-in only: the real pg_net cannot be made to fail from here
do $do$
begin
  if exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname = 'net' and c.relname = 'calls') then
    execute $g$create or replace function net.http_post(url text, body jsonb default '{}', params jsonb default '{}',
                                          headers jsonb default '{}', timeout_milliseconds integer default 5000)
returns bigint language plpgsql as $f$
begin
  raise exception 'network down';
end $f$;$g$;
  end if;
end;
$do$;
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fb473000-0000-4000-8000-000000000020', 'fb473000-0000-4000-8000-000000000021', 'picked_up', 'rider');
select t_assert((select derived_status from orders
                  where id = 'fb473000-0000-4000-8000-000000000020') = 'picked_up',
  'the order moved even though the send failed');
select t_assert((select delivery_state from notifications
                  where order_id = 'fb473000-0000-4000-8000-000000000020' and status_code = 'picked_up')
                = 'pending',
  'and the notification stays pending');

-- a customer reads only their own notifications
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb470000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from notifications) = 0, 'another customer sees none of them');
select set_config('request.jwt.claims', '{"sub":"fb470000-0000-4000-8000-000000000001"}', false);
select t_assert((select count(*) from notifications) = 3, 'the customer sees their own three');
select t_assert(
  not has_function_privilege('authenticated', 'dispatch_notification()', 'execute')
  and not has_function_privilege('authenticated', 'enqueue_order_status_notification()', 'execute'),
  'the trigger functions are not callable by clients');
reset role;
rollback;
