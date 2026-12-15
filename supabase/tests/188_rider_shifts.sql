-- 188: the rider's shift, and the figures of one (0188).
--
-- The hole: `shifts` existed and nothing wrote it, so a rider's day had no
-- start, no end, and his cash had no period to settle against. This file holds
-- the five things that make the row worth having:
--   1. a start opens exactly one shift and puts him online with it, and a
--      second start is refused rather than given a second period;
--   2. the toggle is the same door: going online again adds no shift, going
--      offline closes the one that is open;
--   3. an unfinished delivery refuses the end, and the refusal moves nothing;
--   4. cash does NOT refuse the end (0188's decision), and the closing figures
--      ride out on the answer, because that is what he hands in against;
--   5. the shift's figures are the ledger's own, bounded by the period: a row
--      written before the shift started is outside it, and what is inside it
--      agrees with rider_statement to the piaster;
--   6. a rider cannot write a shift row himself, which is what stopped the row
--      and the flag from disagreeing in the first place.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe17 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
-- the assertion that the money tab's line for the order carries the shift's
-- collected reads the order's code, which 0134 revoked from public
grant execute on function order_code(uuid) to authenticated;

-- 1 customer, 2 rider A, 3 rider B, 4 an approved rider with no riders row
insert into auth.users (id) values
  ('fe170000-0000-4000-8000-000000000001'), ('fe170000-0000-4000-8000-000000000002'),
  ('fe170000-0000-4000-8000-000000000003'), ('fe170000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fe170000-0000-4000-8000-000000000001', 'google', true, 'Shift Customer', '01170000001'),
  ('fe170000-0000-4000-8000-000000000002', 'google', true, 'Shift Rider A', '01170000002'),
  ('fe170000-0000-4000-8000-000000000003', 'google', true, 'Shift Rider B', '01170000003'),
  ('fe170000-0000-4000-8000-000000000004', 'google', true, 'Role Without Row', '01170000004');
insert into user_roles (user_id, role, status) values
  ('fe170000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe170000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fe170000-0000-4000-8000-000000000004', 'rider', 'approved');
-- neither rider is online: this file starts from the state a fresh rider is in
insert into riders (user_id) values
  ('fe170000-0000-4000-8000-000000000002'),
  ('fe170000-0000-4000-8000-000000000003');

insert into vendors (id, type_code, slug, name, status) values
  ('fe171000-0000-4000-8000-00000000000a', 'restaurant', 'sh180', '{"ar": "أ", "en": "Shift Vendor"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fe172000-0000-4000-8000-00000000000a', 'fe171000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 180', array['0222222180']);
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fe173000-0000-4000-8000-000000000001', 'fe170000-0000-4000-8000-000000000001',
   '12 Nile St', '01170000001', 15000, 2500, 0, 17500);
-- one part for rider A, still in flight
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at, is_held, commission_pct) values
  ('fe174000-0000-4000-8000-000000000001', 'fe173000-0000-4000-8000-000000000001',
   'fe171000-0000-4000-8000-00000000000a', 'fe172000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 15000, 0, 0,
   'fe170000-0000-4000-8000-000000000002', now(), false, 20);

-- two helpers: the P0001 message a call refuses with, and the sqlstate any
-- other failure raises (the shift row's own write policy refuses with 42501)
create or replace function t_act_188(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
create or replace function t_state_188(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate;
end $f$;
grant execute on function t_act_188(text) to authenticated;
grant execute on function t_state_188(text) to authenticated;

-- ===== 1. no shift yet: an answer, not an error =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
drop table if exists sh188_sum0; create temp table sh188_sum0 as select rider_shift_summary() as j;
grant all on sh188_sum0 to authenticated;
select t_assert((select j ->> 'shift_id' from sh188_sum0) is null,
  'a rider who has never had a shift gets a payload with no shift id');
select t_assert((select (j ->> 'is_open')::boolean from sh188_sum0) = false, 'and no open shift');
select t_assert((select (j ->> 'has_rider_row')::boolean from sh188_sum0),
  'and is told he has a riders row, so the bar can offer him a start');
select t_assert((select (j ->> 'is_online')::boolean from sh188_sum0) = false, 'and that he is not online');
select t_assert((select (j ->> 'balance')::bigint from sh188_sum0) = 0, 'and his balance');

-- ===== 2. a start: one shift, the flag and the pointer with it =====
drop table if exists sh188_start1; create temp table sh188_start1 as select rider_start_shift() as j;
grant all on sh188_start1 to authenticated;
select t_assert((select j ->> 'shift_id' from sh188_start1) is not null, 'start answers with the shift it opened');
select t_assert((select (j ->> 'is_open')::boolean from sh188_start1), 'and says it is open');
select t_assert((select (j ->> 'is_online')::boolean from sh188_start1), 'and that he is online with it');
select t_assert((select (j ->> 'orders')::int from sh188_start1) = 0, 'with nothing done in it yet');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002' and ended_at is null) = 1,
  'exactly one open shift row exists');
select t_assert((select is_online and current_shift_id is not null
                   from riders where user_id = 'fe170000-0000-4000-8000-000000000002'),
  'the flag is on and the pointer names a shift');

-- ===== 3. a second start is refused, and adds nothing =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_188($q$select rider_start_shift()$q$) = 'rider:shift_open',
  'a second start is refused: one period at a time');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002') = 1,
  'and no second shift row was written');

-- ===== 4. the toggle is the same door =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_188($q$select set_rider_online(true)$q$) = 'ok',
  'going online while on shift is accepted, not an error');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002') = 1,
  'and it opens no second shift');

-- ===== 5. the period bounds the money =====
-- the shift is moved back three hours, so the period is a real window rather
-- than the instant this transaction started (now() is constant inside it), and
-- one row is written before it
update shifts set started_at = now() - interval '3 hours'
 where rider_id = 'fe170000-0000-4000-8000-000000000002' and ended_at is null;
insert into ledger_entries (account_type, account_id, entry_type, amount, created_at)
select 'rider', 'fe170000-0000-4000-8000-000000000002', 'cash_collected', 5000,
       s.started_at - interval '1 hour'
  from shifts s where s.rider_id = 'fe170000-0000-4000-8000-000000000002' and s.ended_at is null;
-- the two rows a delivery writes, on the order, so the money tab's line for
-- that order carries them and the shift can be compared against it
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount, created_at)
select 'rider', 'fe170000-0000-4000-8000-000000000002',
       'fe173000-0000-4000-8000-000000000001', 'fe174000-0000-4000-8000-000000000001',
       'cash_collected', 18500, s.started_at + interval '30 minutes'
  from shifts s where s.rider_id = 'fe170000-0000-4000-8000-000000000002' and s.ended_at is null;
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount, created_at)
select 'rider', 'fe170000-0000-4000-8000-000000000002',
       'fe173000-0000-4000-8000-000000000001', 'fe174000-0000-4000-8000-000000000001',
       'rider_earning', -2500, s.started_at + interval '35 minutes'
  from shifts s where s.rider_id = 'fe170000-0000-4000-8000-000000000002' and s.ended_at is null;

-- ===== 6. an unfinished delivery refuses the end, and moves nothing =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_188($q$select rider_end_shift()$q$) = 'rider:active_part',
  'ending with a delivery in flight is refused');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002' and ended_at is null) = 1,
  'the shift is still open after the refusal');
select t_assert((select is_online from riders where user_id = 'fe170000-0000-4000-8000-000000000002'),
  'and he is still online, so the board still has him');

-- ===== 7. deliver it: the shift's figures, from the ledger =====
-- the delivery: the part is finished (which is what refuses the end), and the
-- two ledger rows above are on the order, which is where the summary counts it
-- from - the same rows it sums the money from, on the same clock
update order_parts set status_code = 'delivered'
 where id = 'fe174000-0000-4000-8000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
drop table if exists sh188_sum1; create temp table sh188_sum1 as select rider_shift_summary() as j;
grant all on sh188_sum1 to authenticated;
select t_assert((select (j ->> 'orders')::int from sh188_sum1) = 1,
  'one delivery inside the shift: one order paid for in the period, not the row before it');
select t_assert((select (j ->> 'collected')::bigint from sh188_sum1) = 18500,
  'the cash taken inside it, and not the row written before it started');
select t_assert((select (j ->> 'earned')::bigint from sh188_sum1) = 2500, 'the cut earned inside it');
select t_assert((select (j ->> 'net')::bigint from sh188_sum1) = 16000,
  'net is the period''s own effect on the balance');
select t_assert((select (j ->> 'balance')::bigint from sh188_sum1) = 21000,
  'the balance is the whole account, the row before the shift included');
select t_assert((select (j ->> 'collected')::bigint + 5000 from sh188_sum1)
                 = (rider_statement() ->> 'collected')::bigint,
  'the shift plus the row before it is the money tab''s collected: one arithmetic');
select t_assert((select (j ->> 'earned')::bigint from sh188_sum1) = (rider_statement() ->> 'earned')::bigint,
  'and the earned figure is the same number the money tab prints');
select t_assert((select (r2 ->> 'collected')::bigint
                   from rider_statement() s2, jsonb_array_elements(s2 -> 'rows') r2
                  where (r2 ->> 'order_code') = order_code('fe173000-0000-4000-8000-000000000001')
                  limit 1) = (select (j ->> 'collected')::bigint from sh188_sum1),
  'and the money tab''s line for that order carries the shift''s collected');

-- ===== 8. cash does not refuse the end =====
drop table if exists sh188_end; create temp table sh188_end as select rider_end_shift() as j;
grant all on sh188_end to authenticated;
select t_assert((select j ->> 'shift_id' from sh188_end) is not null, 'the end answers with the shift it closed');
select t_assert((select (j ->> 'is_open')::boolean from sh188_end) = false, 'closed');
select t_assert((select (j ->> 'collected')::bigint from sh188_end) = 18500,
  'and carries the cash it collected, which is what he hands in against');
select t_assert((select (j ->> 'balance')::bigint from sh188_end) = 21000,
  'and what the account still owes, unsettled and allowed to be');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002' and ended_at is null) = 0,
  'no open shift is left behind');
select t_assert((select not is_online and current_shift_id is null
                   from riders where user_id = 'fe170000-0000-4000-8000-000000000002'),
  'and he is offline with no pointer left over');
select t_assert((select ended_at is not null from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002'), 'the row carries its end');

-- a second end has nothing to close
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_188($q$select rider_end_shift()$q$) = 'rider:no_open_shift',
  'ending a shift that is not running is refused');

-- ===== 9. a new shift is a new period =====
drop table if exists sh188_start2; create temp table sh188_start2 as select rider_start_shift() as j;
grant all on sh188_start2 to authenticated;
select t_assert((select (j ->> 'shift_id') from sh188_start2) is distinct from (select (j ->> 'shift_id') from sh188_start1),
  'the second shift is a new row, not the closed one reopened');
select t_assert((select (j ->> 'collected')::bigint from sh188_start2) = 0,
  'and the closed period''s money is not in it');
select t_assert((select (j ->> 'orders')::int from sh188_start2) = 0, 'nor its deliveries');
-- the toggle is the other switch: it takes him off the board and leaves the
-- period running, because a break is not the end of the day
select t_assert(t_act_188($q$select set_rider_online(false)$q$) = 'ok',
  'going offline is accepted while a shift runs');
reset role;
select t_assert((select not is_online from riders where user_id = 'fe170000-0000-4000-8000-000000000002'),
  'and the flag is off');
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002' and ended_at is null) = 1,
  'the period is still open: a break does not end the day');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_188($q$select rider_end_shift()$q$) = 'ok',
  'and the end is what closes the day, offline or not');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000002' and ended_at is null) = 0,
  'the period is closed');
-- and the other half of the invariant: with the day closed there is no period
-- to be online in, so the flag is refused instead of being set alone
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_188($q$select set_rider_online(true)$q$) = 'rider:no_open_shift',
  'going online with the day closed is refused: the flag needs a period');
reset role;
select t_assert((select not is_online from riders where user_id = 'fe170000-0000-4000-8000-000000000002'),
  'and the refusal left the flag off');

-- ===== 10. someone else's shift is not an empty answer =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_188(format('select rider_shift_summary(%L)',
                                  (select (j ->> 'shift_id') from sh188_start1))) = 'rider:no_shift',
  'a rider asking for another rider''s shift is refused');

-- ===== 11. a role with no riders row cannot start =====
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000004"}', false);
select t_assert(t_act_188($q$select rider_start_shift()$q$) = 'rider:no_rider_row',
  'an approved rider with no riders row cannot start a shift');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000004') = 0,
  'and the refusal wrote no shift row');

-- ===== 12. a customer has no shift of any kind =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000001"}', false);
select t_assert(t_act_188($q$select rider_start_shift()$q$) = 'rider:not_a_rider',
  'a customer cannot start a shift');
select t_assert(t_act_188($q$select rider_end_shift()$q$) = 'rider:not_a_rider',
  'nor end one');

-- ===== 13. the shift row is the server's to write =====
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000002"}', false);
select t_assert(t_state_188(format('insert into shifts (rider_id) values (%L)',
                                   'fe170000-0000-4000-8000-000000000002')) = '42501',
  'a rider cannot insert a shift row of his own: that is how the row and the flag drifted apart');
select t_assert((select count(*) from shifts) = 2,
  'and he still reads his own two shifts');
reset role;

-- ===== 14. a revoked rider cannot start, and the catalog holds one of each =====
-- the users-then-advisory order (0186, 0188) rechecks the role under the lock
update user_roles set status = 'revoked'
 where user_id = 'fe170000-0000-4000-8000-000000000003' and role = 'rider';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe170000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_188($q$select rider_start_shift()$q$) = 'rider:not_a_rider',
  'a revoked rider cannot start a shift');
reset role;
select t_assert((select count(*) from shifts
                  where rider_id = 'fe170000-0000-4000-8000-000000000003') = 0,
  'and the refusal wrote no shift row');
-- 0188 must not put an older body over 0186's: one decision function, and the
-- toggle still carries the users lock
select t_assert((select count(*) from pg_proc where proname = 'admin_decide_rider') = 1,
  'exactly one admin_decide_rider exists: the revision-bound one, no overload');
select t_assert((select prosrc ilike '%for no key update%' from pg_proc
                  where proname = 'set_rider_online'),
  'set_rider_online still takes the users row first');
reset role;
rollback;
