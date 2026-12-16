-- 0090: a rider's own online flag, money statement and deletion request.
-- Refusals first and checked by state, not by error text: the flag does not
-- move, the account is not touched, and a second rider's statement is empty.
-- Runs as the authenticated role. Rolls back. Ids use the fb90 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 rider A, 3 rider B, 4 plain customer with no rider role
insert into auth.users (id) values
  ('fb900000-0000-4000-8000-000000000001'), ('fb900000-0000-4000-8000-000000000002'),
  ('fb900000-0000-4000-8000-000000000003'), ('fb900000-0000-4000-8000-000000000004'),
  ('fb900000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb900000-0000-4000-8000-000000000001', 'google', true, 'Customer One', '01000000001'),
  ('fb900000-0000-4000-8000-000000000002', 'google', true, 'Rider A', '01000000002'),
  ('fb900000-0000-4000-8000-000000000003', 'google', true, 'Rider B', '01000000003'),
  ('fb900000-0000-4000-8000-000000000004', 'google', true, 'Plain Customer', '01000000004'),
  ('fb900000-0000-4000-8000-000000000005', 'google', true, 'Ops Admin', null);
insert into user_roles (user_id, role, status) values
  ('fb900000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb900000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fb900000-0000-4000-8000-000000000005', 'admin', 'approved');
-- A platform rider: vendor_id stays null, which is the case 0053 dispatches on
insert into riders (user_id, is_online) values
  ('fb900000-0000-4000-8000-000000000002', true),
  ('fb900000-0000-4000-8000-000000000003', true);
-- 0188: the flag cannot be on with no period to be on in, so B has an open
-- shift before the test asks him to go online. A's row above is the state the
-- deploy open exists for (online, no shift); this file only reads it.
insert into shifts (id, rider_id, started_at) values
  ('fb905000-0000-4000-8000-000000000001', 'fb900000-0000-4000-8000-000000000003', now());

insert into vendors (id, type_code, slug, name, status) values
  ('fb901000-0000-4000-8000-00000000000a', 'restaurant', 'rd90', '{"ar": "أ", "en": "Vendor A"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fb902000-0000-4000-8000-00000000000a', 'fb901000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 1', array['0222222222']);
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fb903000-0000-4000-8000-000000000001', 'fb900000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 15000, 3125, 0, 18125);
-- one part for rider A, still in flight
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at, is_held, commission_pct) values
  ('fb904000-0000-4000-8000-000000000001', 'fb903000-0000-4000-8000-000000000001',
   'fb901000-0000-4000-8000-00000000000a', 'fb902000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 18500, 0, 0,
   'fb900000-0000-4000-8000-000000000002', now(), false, 20);

-- A's money: collected 18500, earned 2500. B has nothing. A customer row that
-- must never reach a rider's statement.
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount) values
  ('rider', 'fb900000-0000-4000-8000-000000000002', 'fb903000-0000-4000-8000-000000000001',
   'fb904000-0000-4000-8000-000000000001', 'cash_collected', 18500),
  ('rider', 'fb900000-0000-4000-8000-000000000002', 'fb903000-0000-4000-8000-000000000001',
   'fb904000-0000-4000-8000-000000000001', 'rider_earning', -2500),
  ('customer', 'fb900000-0000-4000-8000-000000000004', null, null, 'adjustment', 777);

create or replace function t_act_090(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_090(text) to authenticated;

-- ===== rider A: the flag does not move on a refusal =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_090($q$select set_rider_online(false)$q$) = 'rider:active_part',
  'going offline with a part in flight is refused');
reset role;
select t_assert((select is_online from riders where user_id = 'fb900000-0000-4000-8000-000000000002'),
  'the flag is still true after the refusal');

-- ===== rider A: the statement =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000002"}', false);
create temp table st_a as select rider_statement() as j;
grant all on st_a to authenticated;
select t_assert((select (j ->> 'collected')::bigint from st_a) = 18500, 'collected is the cash taken');
select t_assert((select (j ->> 'earned')::bigint from st_a) = 2500,
  'earned is positive even though the ledger row is negative');
select t_assert((select (j ->> 'balance')::bigint from st_a) = 16000, 'balance is cash still owed');
select t_assert((select (j ->> 'handed_in')::bigint from st_a) = 0, 'nothing handed in yet');
select t_assert((select (j ->> 'is_online')::boolean from st_a), 'the statement carries the flag');
select t_assert((select jsonb_array_length(j -> 'rows') from st_a) = 2, 'A sees exactly their two rows');
-- The customer row above carries the amount 777, and that is the mark of it:
-- a rider's statement must never hold it. Read the amount, not the serialised
-- JSON, because every row also carries timestamps and one of them is enough to
-- make a text search match by accident (15 Dec 2026: the clock's microseconds
-- read 563777 and the text search failed on rider A's own row).
select t_assert(not exists (
  select 1
    from jsonb_array_elements((select j -> 'rows' from st_a)) as r
   where (r ->> 'amount')::bigint = 777
), 'a customer row never reaches a rider');

-- ===== rider B: empty, not someone else's =====
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000003"}', false);
select t_assert((select jsonb_array_length(rider_statement() -> 'rows')) = 0,
  'rider B sees no rows at all, not A''s');
select t_assert((rider_statement() ->> 'balance')::bigint = 0, 'rider B''s balance is zero');
select t_assert(t_act_090($q$select set_rider_online(true)$q$) = 'ok',
  'a rider with nothing in flight can go online');
reset role;
select t_assert((select is_online from riders where user_id = 'fb900000-0000-4000-8000-000000000003'),
  'B''s flag is set by their own call');

-- ===== the deletion request: refused, and the account is untouched =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_090($q$select request_my_account_deletion()$q$) = 'rider:cash_unsettled',
  'a rider holding cash cannot ask for deletion');
reset role;
select t_assert((select deletion_requested_at is null and display_name = 'Rider A'
                   from users where id = 'fb900000-0000-4000-8000-000000000002'),
  'the refusal left the account exactly as it was');

-- hand the cash in, the part still in flight
insert into settlements (account_type, account_id, amount, note)
  values ('rider', 'fb900000-0000-4000-8000-000000000002', 16000, 'hand in');
insert into ledger_entries (account_type, account_id, entry_type, amount)
  values ('rider', 'fb900000-0000-4000-8000-000000000002', 'settlement', -16000);
-- the hand-in is visible in the statement: handed_in is the settled amount and
-- the balance is back to zero
select t_assert((select (rider_statement() ->> 'handed_in')::bigint) = 16000,
  'the statement shows what was handed in');
select t_assert((select (rider_statement() ->> 'balance')::bigint) = 0,
  'the balance is zero once the cash is handed in');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_090($q$select request_my_account_deletion()$q$) = 'rider:active_part',
  'a rider with a delivery in flight cannot ask for deletion');
reset role;
select t_assert((select deletion_requested_at is null from users
                  where id = 'fb900000-0000-4000-8000-000000000002'),
  'still untouched while the delivery is open');

-- finish the part, then the request goes through and nothing is wiped
update order_parts set status_code = 'delivered'
 where id = 'fb904000-0000-4000-8000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_090($q$select request_my_account_deletion()$q$) = 'ok',
  'with nothing in flight and nothing owed, the request is taken');
reset role;
select t_assert((select deletion_requested_at is not null and display_name = 'Rider A'
                   from users where id = 'fb900000-0000-4000-8000-000000000002'),
  'the request is recorded and the account still exists');

-- the ops side, and who may not call it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_090($q$select admin_clear_account_deletion('fb900000-0000-4000-8000-000000000002')$q$)
  = 'rider:not_admin', 'a rider cannot clear their own request');
reset role;
-- the ops side calls as an approved admin: reset role restores the database role but
-- leaves request.jwt.claims alone, so the claims have to name the admin explicitly
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000005"}', false);
select admin_clear_account_deletion('fb900000-0000-4000-8000-000000000002');
select t_assert((select deletion_requested_at is null from users
                  where id = 'fb900000-0000-4000-8000-000000000002'), 'ops cleared the request');

-- 0210: the clear is on the trail with the request it removed, and a second clear
-- that finds nothing writes nothing
select t_assert((select count(*) from audit_log
                  where action = 'admin_clear_account_deletion'
                    and row_id = 'fb900000-0000-4000-8000-000000000002'
                    and actor_id = 'fb900000-0000-4000-8000-000000000005') = 1,
  'clearing a deletion request is on the audit log, naming the admin');
select t_assert((select diff ->> 'requested_at' from audit_log
                  where action = 'admin_clear_account_deletion'
                    and row_id = 'fb900000-0000-4000-8000-000000000002') is not null,
  'and carries the request it cleared');
select admin_clear_account_deletion('fb900000-0000-4000-8000-000000000002');
select t_assert((select count(*) from audit_log
                  where action = 'admin_clear_account_deletion'
                    and row_id = 'fb900000-0000-4000-8000-000000000002') = 1,
  'a second clear that finds nothing writes no second row');

-- ===== an account with no rider role =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000004"}', false);
select t_assert(t_act_090($q$select set_rider_online(true)$q$) = 'rider:not_a_rider',
  'a customer cannot set a rider flag');
select t_assert(t_act_090($q$select rider_statement()$q$) = 'rider:not_a_rider',
  'a customer cannot read a rider statement');
select t_assert(t_act_090($q$select request_my_account_deletion()$q$) = 'rider:not_a_rider',
  'a customer keeps the delete_my_account path, not this one');
reset role;
rollback;
