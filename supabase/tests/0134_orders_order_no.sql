-- 0134: every order has a number of its own, so a code names one order.
--
-- The bite is A against B: two orders whose ids share their first six hex
-- characters, so before 0134 both printed MK-FD1300, a code search answered
-- both, and support could not tell them apart from the number the customer
-- read out. After it they print different codes and the search for one answers
-- one. C keeps a letter in its first six characters, so its code is not digits
-- and still has to resolve through the text search.
--
-- Ids use the fd13 prefix. Rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- orders left by earlier tests would fill the first page: move them far back, so
-- the four below are the newest and a default page holds them
update orders set placed_at = placed_at - interval '3 years';

insert into auth.users (id) values
  ('fd130000-0000-4000-8000-0000000000a1'),
  ('fd130000-0000-4000-8000-0000000000b1');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fd130000-0000-4000-8000-0000000000a1', 'google', true, 'Admin 134', 'a134@s.example'),
  ('fd130000-0000-4000-8000-0000000000b1', 'google', true, 'Cust 134', 'c134@s.example');
insert into user_roles (user_id, role, status) values
  ('fd130000-0000-4000-8000-0000000000a1', 'admin', 'approved');

insert into orders (id, customer_id, placed_at) values
  ('fd130000-0000-4000-8000-000000000001', 'fd130000-0000-4000-8000-0000000000b1', now() - interval '3 days'),
  ('fd130000-0000-4000-8000-000000000002', 'fd130000-0000-4000-8000-0000000000b1', now() - interval '2 days'),
  ('fd1a0000-0000-4000-8000-000000000001', 'fd130000-0000-4000-8000-0000000000b1', now() - interval '1 day'),
  ('12345600-0000-4000-8000-000000000001', 'fd130000-0000-4000-8000-0000000000a1', now() - interval '4 days');

-- A, B, C, D as letters, so an assertion reads which orders answered
create or replace function t_ord_names(p_json jsonb) returns text
language sql immutable as $f$
  select coalesce(string_agg(case r ->> 'id'
                               when 'fd130000-0000-4000-8000-000000000001' then 'A'
                               when 'fd130000-0000-4000-8000-000000000002' then 'B'
                               when 'fd1a0000-0000-4000-8000-000000000001' then 'C'
                               when '12345600-0000-4000-8000-000000000001' then 'E'
                               when 'fd130000-0000-4000-8000-000000000004' then 'D'
                             end, ',' order by r ->> 'id'), '')
    from jsonb_array_elements(p_json -> 'rows') r
   where (r ->> 'id') in ('fd130000-0000-4000-8000-000000000001',
                          'fd130000-0000-4000-8000-000000000002',
                          'fd1a0000-0000-4000-8000-000000000001',
                          '12345600-0000-4000-8000-000000000001',
                          'fd130000-0000-4000-8000-000000000004')
$f$;
grant execute on function t_ord_names(jsonb) to authenticated;

-- what the old code did with these two ids, kept resolvable for a screenshot
select t_assert(order_code_legacy('fd130000-0000-4000-8000-000000000001') = 'MK-FD1300',
  'the legacy code of A is the old MK- plus six hex');
select t_assert(order_code_legacy('fd130000-0000-4000-8000-000000000002')
                = order_code_legacy('fd130000-0000-4000-8000-000000000001'),
  'A and B printed one code before 0134: that is the bug this migration fixes');

-- E is the other half of keeping the old code: its prefix is all digits, so its
-- code is also a number, and no order carries that number
select t_assert(order_code_legacy('12345600-0000-4000-8000-000000000001') = 'MK-123456',
  'E''s legacy code is all digits');
select t_assert(not exists (select 1 from orders where order_no = 123456),
  'no order carries the number 123456, so those digits are only a legacy code');

-- the fix: one number each, printed from the number
select t_assert(order_code('fd130000-0000-4000-8000-000000000001')
                <> order_code('fd130000-0000-4000-8000-000000000002'),
  'A and B have different codes now');
select t_assert(order_code('fd130000-0000-4000-8000-000000000001')
                = 'MK-' || lpad((select order_no::text from orders
                                  where id = 'fd130000-0000-4000-8000-000000000001'), 6, '0'),
  'the code is MK- and the order number, padded to six digits');
select t_assert(order_code('fd130000-0000-4000-8000-000000000001') ~ '^MK-[0-9]{6,}$',
  'the code is MK- and digits');

select t_assert((select count(*) from orders where order_no is null) = 0,
  'every order has a number');
select t_assert((select count(*) from (select order_no from orders
                                        group by order_no having count(*) > 1) d) = 0,
  'no two orders share a number');

-- the index, not only the backfill: a second order cannot take a printed number
do $u$ begin
  begin
    insert into orders (id, customer_id, order_no)
      values ('fd130000-0000-4000-8000-0000000000ff', 'fd130000-0000-4000-8000-0000000000b1',
              (select order_no from orders where id = 'fd130000-0000-4000-8000-000000000001'));
    raise exception 'TEST FAILED: a second order took a number that is already printed';
  exception when unique_violation then null;
  end;
end $u$;

-- a new order takes the next number, above every order that exists
insert into orders (id, customer_id, placed_at)
  values ('fd130000-0000-4000-8000-000000000004', 'fd130000-0000-4000-8000-0000000000b1', now());
select t_assert((select order_no from orders where id = 'fd130000-0000-4000-8000-000000000004')
                > (select max(order_no) from orders where id <> 'fd130000-0000-4000-8000-000000000004'),
  'a new order takes a number above every order that exists');

-- lpad pads to the length it is given and truncates past it, so a number longer
-- than six digits has to set the length: without that this order prints
-- MK-123456, a code belonging to no order of its own
insert into orders (id, customer_id, order_no, placed_at)
  values ('fd130000-0000-4000-8000-000000000007', 'fd130000-0000-4000-8000-0000000000b1', 1234567, now());
select t_assert(order_code('fd130000-0000-4000-8000-000000000007') = 'MK-1234567',
  'order 1234567 keeps seven digits rather than printing a wrong six');

-- the function reads a row now, so it is not something a client may call
select t_assert(not has_function_privilege('anon', 'order_code(uuid)', 'execute'),
  'anon cannot call order_code');
select t_assert(not has_function_privilege('authenticated', 'order_code(uuid)', 'execute'),
  'a signed-in client cannot call order_code');

-- the search: a whole code is the number, so it answers one order. The codes
-- are read as the owner and handed over, because a client cannot call order_code
create temp table t_codes as
  select order_code('fd130000-0000-4000-8000-000000000001') as a,
         lower(order_code('fd130000-0000-4000-8000-000000000002')) as b;
grant select on t_codes to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd130000-0000-4000-8000-0000000000a1"}', false);
select t_assert(t_ord_names(admin_orders_search(p_query => (select a from t_codes))) = 'A',
  'a code search answers the one order whose number it is, not the order it used to share a code with');
select t_assert(t_ord_names(admin_orders_search(p_query => (select b from t_codes))) = 'B',
  'the code search is not case sensitive');
select t_assert(t_ord_names(admin_orders_search(p_query => 'MK-FD1A00')) = 'C',
  'a code from before 0134 with a letter in it still finds its order');
select t_assert(t_ord_names(admin_orders_search(p_query => 'MK-123456')) = 'E',
  'an all-digit code from before 0134, with no order carrying that number, is found on the second pass');
select t_assert(t_ord_names(admin_orders_search(p_query => 'Cust 134')) = 'A,B,D,C',
  'a name still searches the name');

reset role;
rollback;
