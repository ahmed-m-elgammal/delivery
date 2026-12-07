-- 0071: admin_orders_search. Search is plain text; period uses Cairo days; the
-- page cursor keeps working with filters. Rolls back. Ids use the fe71 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) select ('fe710000-0000-4000-8000-0000000000' || n)::uuid
  from (values ('01'),('02'),('03')) v(n);
insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
  ('fe710000-0000-4000-8000-000000000001', 'google', true, 'Admin 71', 'a71@s.example', null),
  ('fe710000-0000-4000-8000-000000000002', 'google', true, 'Mona Zaki', 'm71@s.example', '+201011112222'),
  ('fe710000-0000-4000-8000-000000000003', 'google', true, 'Omar_100%', 'o71@s.example', '+201099998888');
insert into user_roles (user_id, role, status) values ('fe710000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe711000-0000-4000-8000-00000000000a', 'restaurant', 's71-a', '{"en": "A"}', 'active');

-- orders left by earlier tests would fill the first page: move them far back
update orders set placed_at = placed_at - interval '3 years';

-- O1 delivery by Mona three days ago; O2 pickup by Omar yesterday; O3 delivery by Omar at 00:30 Cairo yesterday
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable, placed_at, derived_status) values
  ('fe713000-0000-4000-8000-000000000001', 'fe710000-0000-4000-8000-000000000002', 4000, 1000, 5000, now() - interval '3 days', 'delivered'),
  ('fe713100-0000-4000-8000-000000000002', 'fe710000-0000-4000-8000-000000000003', 2000, 0, 2000, now() - interval '1 day', 'collected'),
  ('fe713200-0000-4000-8000-000000000003', 'fe710000-0000-4000-8000-000000000003', 1500, 1000, 2500,
   (((now() at time zone 'Africa/Cairo')::date - 1)::timestamp + interval '30 minutes') at time zone 'Africa/Cairo', 'placed');
insert into order_parts (id, order_id, vendor_id, fulfilment, flow_code, items_total) values
  ('fe714000-0000-4000-8000-000000000001', 'fe713000-0000-4000-8000-000000000001', 'fe711000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 4000),
  ('fe714000-0000-4000-8000-000000000002', 'fe713100-0000-4000-8000-000000000002', 'fe711000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 2000),
  ('fe714000-0000-4000-8000-000000000003', 'fe713200-0000-4000-8000-000000000003', 'fe711000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 1500);

create or replace function t_srch_msg(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_srch_msg(text) to authenticated;

-- ids of my three orders among the rows a call returns
create or replace function t_srch_ids(p_json jsonb) returns text
language sql immutable as $f$
  select coalesce(string_agg(right(r ->> 'id', 1), ',' order by right(r ->> 'id', 1)), '')
    from jsonb_array_elements(p_json -> 'rows') r
   where r ->> 'id' like 'fe713%'
$f$;
grant execute on function t_srch_ids(jsonb) to authenticated;

select t_assert(not has_function_privilege('anon', 'admin_orders_search(text, date, date, text, text, text, int, uuid, uuid, uuid, boolean)', 'execute'),
  'anon cannot search orders');
-- order_code is not executable by a client (0134): read the code as the owner
create temp table t_srch_code as
  select lower(order_code('fe713100-0000-4000-8000-000000000002')) as c;
grant select on t_srch_code to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe710000-0000-4000-8000-000000000002"}', false);
select t_assert(t_srch_msg($q$select admin_orders_search()$q$) = 'admin_orders:not_admin', 'a customer cannot search');
select set_config('request.jwt.claims', '', false);
select t_assert(t_srch_msg($q$select admin_orders_search()$q$) = 'admin_orders:not_signed_in', 'nobody gets an error');
select set_config('request.jwt.claims', '{"sub":"fe710000-0000-4000-8000-000000000001"}', false);

select t_assert(t_srch_msg($q$select admin_orders_search(p_fulfilment => 'cash')$q$) = 'admin_orders:invalid_filter', 'an unknown fulfilment is refused');
select t_assert(t_srch_msg($q$select admin_orders_search(p_from => '2026-12-10', p_to => '2026-12-01')$q$) = 'admin_orders:invalid_filter', 'a period that ends before it starts is refused');
select t_assert(t_srch_msg($q$select admin_orders_search(p_query => repeat('x', 65))$q$) = 'admin_orders:invalid_filter', 'a long query is refused');

select t_assert(t_srch_ids(admin_orders_search(p_size => 50)) = '1,2,3', 'no filter lists every order');
select t_assert(t_srch_ids(admin_orders_search(p_fulfilment => 'pickup')) = '2', 'pickup only');
select t_assert(t_srch_ids(admin_orders_search(p_fulfilment => 'delivery')) = '1,3', 'delivery only');
select t_assert(t_srch_ids(admin_orders_search(p_status => 'delivered')) = '1', 'status still filters');
select t_assert(t_srch_ids(admin_orders_search(p_query => 'zaki')) = '1', 'search finds a customer name, any case');
select t_assert(t_srch_ids(admin_orders_search(p_query => '0111122')) = '1', 'search finds part of a phone');
select t_assert(t_srch_ids(admin_orders_search(p_query => (select c from t_srch_code))) = '2', 'search finds an order number');
select t_assert(t_srch_ids(admin_orders_search(p_query => '7131')) = '2', 'a part of the number is enough, ids have distinct first characters');
select t_assert(t_srch_ids(admin_orders_search(p_query => 'omar')) = '2,3', 'two orders for one name');
select t_assert(t_srch_ids(admin_orders_search(p_query => '100%')) = '2,3', 'a percent sign is text, not a pattern');
select t_assert(t_srch_ids(admin_orders_search(p_query => 'm_na')) = '', 'an underscore is text, not a pattern');
select t_assert(t_srch_ids(admin_orders_search(p_query => '   ')) = '1,2,3', 'a blank query is no search');
select t_assert(t_srch_ids(admin_orders_search(p_query => 'omar', p_fulfilment => 'delivery')) = '3', 'filters combine');

-- period: Cairo days, both ends inclusive; O3 at 00:30 Cairo yesterday is yesterday, not the day before
select t_assert(t_srch_ids(admin_orders_search(
  p_from => (now() at time zone 'Africa/Cairo')::date - 1, p_to => (now() at time zone 'Africa/Cairo')::date - 1)) = '2,3',
  'yesterday holds the pickup and the 00:30 order');
select t_assert(t_srch_ids(admin_orders_search(
  p_to => (now() at time zone 'Africa/Cairo')::date - 2)) = '1', 'a period with only an end holds what came before');
select t_assert(t_srch_ids(admin_orders_search(
  p_from => (now() at time zone 'Africa/Cairo')::date - 3, p_to => (now() at time zone 'Africa/Cairo')::date - 3)) like '%1%', 'the first day of a period counts');

-- the cursor works with a filter
create temporary table t_srch_page on commit drop as
  select admin_orders_search(p_query => 'omar', p_size => 1) as j;
grant select on t_srch_page to authenticated;
select t_assert((select j ->> 'nextCursor' from t_srch_page) is not null, 'a full page gives a cursor');
select t_assert(t_srch_ids(admin_orders_search(p_query => 'omar', p_size => 1,
  p_cursor => (select j ->> 'nextCursor' from t_srch_page))) <> t_srch_ids((select j from t_srch_page)),
  'the next page is another order');

reset role;
rollback;
