-- Extra per-role RLS negative tests: cross-customer, cross-vendor, unrelated
-- rider, anonymous, requested admin, and client writes to server-only tables.
-- Grants full DML to the test role (as Supabase grants `authenticated`) so a
-- denial here comes from RLS, not from a missing grant. Rolls back.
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
  -- managed Supabase: schema auth is read-only; the built-in auth.uid
  -- reads request.jwt.claims, which the suite sets for each identity
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
drop role if exists test_rls_neg;
create role test_rls_neg nologin;
grant usage on schema public to test_rls_neg;
do $wrap$
begin
  execute 'grant usage on schema auth to test_rls_neg';
  execute 'grant execute on function auth.uid() to test_rls_neg';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to test_rls_neg;
grant usage on all sequences in schema public to test_rls_neg;

-- returns rows affected, or -1 when RLS or a trigger refused the statement
create function try_write(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
exception when others then
  return -1;
end $$;
grant execute on function try_write(text) to test_rls_neg;

insert into auth.users (id) values
  ('d1000000-0000-0000-0000-00000000000a'), ('d1000000-0000-0000-0000-00000000000b'),
  ('d1000000-0000-0000-0000-0000000000c1'), ('d1000000-0000-0000-0000-0000000000c2'),
  ('d1000000-0000-0000-0000-0000000000e1'), ('d1000000-0000-0000-0000-0000000000e2'),
  ('d1000000-0000-0000-0000-0000000000f1'), ('d1000000-0000-0000-0000-0000000000f2');
insert into users (id, auth_provider)
  select id, 'google' from auth.users where id::text like 'd1000000%';
insert into user_roles (user_id, role, status) values
  ('d1000000-0000-0000-0000-0000000000f1', 'admin', 'approved'),
  ('d1000000-0000-0000-0000-0000000000f2', 'admin', 'requested');
insert into vendors (id, type_code, slug, name, status) values
  ('d2000000-0000-0000-0000-000000000001', 'restaurant', 'neg-v1', '{"en":"V1"}', 'active'),
  ('d2000000-0000-0000-0000-000000000002', 'restaurant', 'neg-v2', '{"en":"V2"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('d2000000-0000-0000-0000-000000000001', 'd1000000-0000-0000-0000-0000000000c1'),
  ('d2000000-0000-0000-0000-000000000002', 'd1000000-0000-0000-0000-0000000000c2');
insert into orders (id, customer_id, items_total, total_payable) values
  ('d3000000-0000-0000-0000-00000000000a', 'd1000000-0000-0000-0000-00000000000a', 1000, 3500),
  ('d3000000-0000-0000-0000-00000000000b', 'd1000000-0000-0000-0000-00000000000b', 2000, 4500);
insert into order_parts (id, order_id, vendor_id, flow_code, rider_id) values
  ('d4000000-0000-0000-0000-00000000000a', 'd3000000-0000-0000-0000-00000000000a', 'd2000000-0000-0000-0000-000000000001', 'delivery_platform', 'd1000000-0000-0000-0000-0000000000e1'),
  ('d4000000-0000-0000-0000-00000000000b', 'd3000000-0000-0000-0000-00000000000b', 'd2000000-0000-0000-0000-000000000002', 'delivery_platform', null);
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('d4000000-0000-0000-0000-00000000000a', '{"en":"x"}', 1, 1000, 1000),
  ('d4000000-0000-0000-0000-00000000000b', '{"en":"y"}', 1, 2000, 2000);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('d3000000-0000-0000-0000-00000000000a', 'd4000000-0000-0000-0000-00000000000a', 'placed', 'system'),
  ('d3000000-0000-0000-0000-00000000000b', 'd4000000-0000-0000-0000-00000000000b', 'placed', 'system');
alter table addresses alter column location drop not null; -- fixture only, avoids a postgis-only literal
insert into addresses (user_id, label, line, phone) values
  ('d1000000-0000-0000-0000-00000000000a', 'home', 'A street', '01000000001'),
  ('d1000000-0000-0000-0000-00000000000b', 'home', 'B street', '01000000002');
insert into notifications (user_id, type) values
  ('d1000000-0000-0000-0000-00000000000a', 'status'), ('d1000000-0000-0000-0000-00000000000b', 'status');
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('rider', 'd1000000-0000-0000-0000-0000000000e1', 'd3000000-0000-0000-0000-00000000000a', 'cash_collected', 3500);

-- CUSTOMER B: never sees customer A's data
set role test_rls_neg;
select set_config('request.jwt.claims', '{"sub":"d1000000-0000-0000-0000-00000000000b"}', false);
select t_assert((select count(*) from orders) = 1 and (select count(*) from orders where customer_id <> auth.uid()) = 0, 'customer B sees only own orders');
select t_assert((select count(*) from order_parts where order_id = 'd3000000-0000-0000-0000-00000000000a') = 0, 'customer B cannot read A parts');
select t_assert((select count(*) from order_items where part_id = 'd4000000-0000-0000-0000-00000000000a') = 0, 'customer B cannot read A order items');
select t_assert((select count(*) from order_events where order_id = 'd3000000-0000-0000-0000-00000000000a') = 0, 'customer B cannot read A order events');
select t_assert((select count(*) from addresses where user_id <> auth.uid()) = 0, 'customer B cannot read A addresses');
select t_assert((select count(*) from notifications where user_id <> auth.uid()) = 0, 'customer B cannot read A notifications');
select t_assert((select count(*) from users where id <> auth.uid()) = 0, 'customer B cannot read other users');
select t_assert((select count(*) from ledger_entries) = 0, 'customer sees no ledger');
select t_assert((select count(*) from user_roles) = 0, 'customer sees no role grants');
select t_assert((select count(*) from audit_log) = 0 and (select count(*) from settings_history) = 0, 'customer sees no audit or settings history');
-- client writes to server-only tables are refused or touch nothing
select t_assert(try_write($$update orders set total_payable = 1 where id = 'd3000000-0000-0000-0000-00000000000b'$$) <= 0, 'customer cannot edit own order totals');
select t_assert(try_write($$update orders set total_payable = 1 where id = 'd3000000-0000-0000-0000-00000000000a'$$) <= 0, 'customer cannot edit A order');
select t_assert(try_write($$insert into orders (customer_id) values (auth.uid())$$) = -1, 'customer cannot insert orders directly (server places orders)');
select t_assert(try_write($$insert into ledger_entries (account_type, account_id, entry_type, amount) values ('rider', auth.uid(), 'cash_collected', -9999)$$) = -1, 'customer cannot write the ledger');
select t_assert(try_write($$insert into user_roles (user_id, role, status) values (auth.uid(), 'admin', 'approved')$$) = -1, 'customer cannot grant self admin');
select t_assert(try_write($$update settings set value = '0' where key = 'commission_pct'$$) <= 0, 'customer cannot change settings');
select t_assert(try_write($$insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by) values ('HACK','platform','products','percent',100, now(), now()+interval '1 day','active','platform')$$) = -1, 'customer cannot create promos');
select t_assert(try_write($$insert into promo_uses (promo_id, user_id, order_id, amount) select (select id from promos limit 1), auth.uid(), 'd3000000-0000-0000-0000-00000000000b', 1$$) <= 0, 'customer cannot write promo uses');
select t_assert(try_write($$insert into order_events (order_id, status_code, actor_role) values ('d3000000-0000-0000-0000-00000000000b', 'delivered', 'customer')$$) = -1, 'customer cannot forge status events');
select t_assert(try_write($$delete from order_events$$) <= 0, 'events cannot be deleted');
select t_assert(try_write($$update users set is_flagged = true where id = auth.uid()$$) = -1, 'customer cannot touch account-control fields');
select t_assert(try_write($$update addresses set line = 'hack' where user_id = 'd1000000-0000-0000-0000-00000000000a'$$) = 0, 'customer cannot edit A address');
select t_assert(try_write($$update notifications set read_at = now() where user_id = 'd1000000-0000-0000-0000-00000000000a'$$) = 0, 'customer cannot mark A notifications read');
reset role;

-- VENDOR V2 staff: nothing of vendor V1
set role test_rls_neg;
select set_config('request.jwt.claims', '{"sub":"d1000000-0000-0000-0000-0000000000c2"}', false);
select t_assert((select count(*) from order_parts where vendor_id = 'd2000000-0000-0000-0000-000000000001') = 0, 'V2 staff cannot read V1 parts');
select t_assert((select count(*) from order_parts where vendor_id = 'd2000000-0000-0000-0000-000000000002') = 1, 'V2 staff reads own parts');
select t_assert((select count(*) from order_items where part_id = 'd4000000-0000-0000-0000-00000000000a') = 0, 'V2 staff cannot read V1 order items');
select t_assert((select count(*) from orders where id = 'd3000000-0000-0000-0000-00000000000a') = 0, 'V2 staff cannot read V1 order header');
select t_assert((select count(*) from ledger_entries) = 0, 'vendor staff cannot read ledger entries of riders');
select t_assert(try_write($$update order_parts set status_code = 'accepted' where id = 'd4000000-0000-0000-0000-00000000000a'$$) <= 0, 'V2 staff cannot change V1 part status');
select t_assert(try_write($$update vendors set status = 'suspended' where id = 'd2000000-0000-0000-0000-000000000001'$$) <= 0, 'V2 staff cannot edit V1 vendor');
select t_assert(try_write($$insert into items (vendor_id, name) values ('d2000000-0000-0000-0000-000000000001', '{"en":"z"}')$$) = -1, 'V2 staff cannot add items to V1');
select t_assert(try_write($$insert into vendor_staff (vendor_id, user_id) values ('d2000000-0000-0000-0000-000000000001', auth.uid())$$) = -1, 'staff cannot add self to another vendor');
select t_assert(try_write($$update users set display_name = 'x' where id = 'd1000000-0000-0000-0000-00000000000a'$$) = 0, 'staff cannot edit a customer');
reset role;

-- RIDER E1 (assigned to part A) vs unrelated rider E2
set role test_rls_neg;
select set_config('request.jwt.claims', '{"sub":"d1000000-0000-0000-0000-0000000000e2"}', false);
select t_assert((select count(*) from order_parts where rider_id is distinct from auth.uid() and vendor_id = 'd2000000-0000-0000-0000-000000000001') = 0, 'unrelated rider cannot read V1 parts assigned to someone else');
select t_assert((select count(*) from ledger_entries) = 0, 'unrelated rider cannot read another rider ledger');
select t_assert((select count(*) from orders where id = 'd3000000-0000-0000-0000-00000000000a') = 0, 'unrelated rider cannot read the order header');
select t_assert(try_write($$update order_parts set rider_id = auth.uid() where id = 'd4000000-0000-0000-0000-00000000000a'$$) <= 0, 'rider cannot steal an assigned part directly');
reset role;
set role test_rls_neg;
select set_config('request.jwt.claims', '{"sub":"d1000000-0000-0000-0000-0000000000e1"}', false);
select t_assert((select count(*) from order_parts where id = 'd4000000-0000-0000-0000-00000000000a') = 1, 'assigned rider reads own part');
select t_assert(try_write($$insert into ledger_entries (account_type, account_id, entry_type, amount) values ('rider', auth.uid(), 'cash_collected', -3500)$$) = -1, 'rider cannot write own ledger');
select t_assert(try_write($$update ledger_entries set amount = 0$$) <= 0, 'ledger entries cannot be edited by a rider');
reset role;

-- REQUESTED admin and ANONYMOUS get nothing admin-only
set role test_rls_neg;
select set_config('request.jwt.claims', '{"sub":"d1000000-0000-0000-0000-0000000000f2"}', false);
select t_assert(not is_admin(), 'requested admin role is not admin');
select t_assert((select count(*) from orders) = 0 and (select count(*) from ledger_entries) = 0 and (select count(*) from user_roles where user_id <> auth.uid()) = 0, 'requested admin reads nothing admin-only');
reset role;
set role test_rls_neg;
select set_config('request.jwt.claims', '', false);
select t_assert((select count(*) from orders) = 0 and (select count(*) from users) = 0 and (select count(*) from order_parts) = 0
  and (select count(*) from notifications) = 0 and (select count(*) from addresses) = 0 and (select count(*) from ledger_entries) = 0, 'anonymous reads no private table');
select t_assert(try_write($$insert into orders (customer_id) values ('d1000000-0000-0000-0000-00000000000a')$$) = -1, 'anonymous cannot insert orders');
reset role;

-- ADMIN sees everything on the key tables (sanity, so the negatives above are not trivially empty)
set role test_rls_neg;
select set_config('request.jwt.claims', '{"sub":"d1000000-0000-0000-0000-0000000000f1"}', false);
select t_assert((select count(*) from orders where id::text like 'd3000000%') = 2 and (select count(*) from ledger_entries where order_id::text like 'd3000000%') = 1, 'approved admin reads orders and ledger');
reset role;
rollback;
