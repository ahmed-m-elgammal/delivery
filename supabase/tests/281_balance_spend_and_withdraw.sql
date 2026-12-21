-- 0284/0286: spending the balance, and asking for it back in cash.
-- Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc281000-0000-4000-8000-000000000001'),
  ('fc281000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc281000-0000-4000-8000-000000000001', 'google', true, 'T281 Admin', '01000028101'),
  ('fc281000-0000-4000-8000-000000000002', 'google', true, 'T281 Customer', '01000028102');
insert into user_roles (user_id, role, status) values
  ('fc281000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc281100-0000-4000-8000-000000000001', 'restaurant', 't281-shop',
   '{"ar": "مطبخ", "en": "T281 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc281200-0000-4000-8000-000000000001', 'fc281100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', array['01111111111']);
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc281300-0000-4000-8000-000000000001', 'fc281000-0000-4000-8000-000000000002', 'cash', 400, now()),
  ('fc281300-0000-4000-8000-000000000002', 'fc281000-0000-4000-8000-000000000002', 'cash', 100000, now());
-- the first part carries the order's money as items, which is what an order
-- looks like: without it the whole 400 would be a delivery fee, and 0290 gives
-- the fee back only once every part is dead
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode, items_total) values
  ('fc281400-0000-4000-8000-000000000001', 'fc281300-0000-4000-8000-000000000001',
   'fc281100-0000-4000-8000-000000000001', 'fc281200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 400),
  ('fc281400-0000-4000-8000-000000000002', 'fc281300-0000-4000-8000-000000000002',
   'fc281100-0000-4000-8000-000000000001', 'fc281200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 100000);

-- a thousand piasters of refund money, as 0282 would have credited it
select customer_balance_credit('fc281000-0000-4000-8000-000000000002', 1000,
                               'refund_order', 'claim', 'fc281900-0000-4000-8000-000000000001');

create or replace function t_fails_281(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_281(text, text) to authenticated;

-- 1. paying an order from the balance
select t_as_authenticated('fc281000-0000-4000-8000-000000000002');
select t_assert(
  (pay_order_from_balance('fc281300-0000-4000-8000-000000000001') ->> 'ok')::boolean,
  'the customer pays an order from his balance');
select t_assert(
  (select payment_method from orders where id = 'fc281300-0000-4000-8000-000000000001') = 'balance',
  'the order becomes a balance order');
select t_assert(
  not method_collects_at_door('balance'),
  'and the rider collects nothing at the door');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 600,
  'the balance drops by the order total');
select t_assert(
  (pay_order_from_balance('fc281300-0000-4000-8000-000000000001') ->> 'already')::boolean,
  'the same call twice is the same payment');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 600,
  'and does not take the money twice');

-- 2. a balance that does not cover the order pays nothing
select t_assert(
  t_fails_281($q$select pay_order_from_balance('fc281300-0000-4000-8000-000000000002')$q$, '22023'),
  'an order the balance cannot cover is refused');
select t_assert(
  (select payment_method from orders where id = 'fc281300-0000-4000-8000-000000000002') = 'cash',
  'and the order is left exactly as it was');

-- 3. the order is cancelled: the money returns to the balance, not to a cash list
-- The cancellation goes the way cancel_order (0036) makes it: the part dies
-- through its own event and the order then carries cancelled_at. Writing the
-- column alone leaves a live part behind, and 0290's fee share waits while any
-- part is alive - by design, because a part still open means the trip may still
-- happen.
reset role;
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc281300-0000-4000-8000-000000000001', 'fc281400-0000-4000-8000-000000000001', 'cancelled', 'admin');
update orders set cancelled_at = now() where id = 'fc281300-0000-4000-8000-000000000001';
select t_as_authenticated('fc281000-0000-4000-8000-000000000002');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 1000,
  'a cancelled balance order pays the money back into the balance');
select t_assert(
  (select count(*) from customer_balance_entries
    where order_id = 'fc281300-0000-4000-8000-000000000001' and reason = 'refund_order') = 1,
  'as one credit row of its own');
reset role;
update orders set cancelled_at = now() where id = 'fc281300-0000-4000-8000-000000000001';
select t_as_authenticated('fc281000-0000-4000-8000-000000000002');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 1000,
  'and cancelling again does not pay it twice');

-- 4. asking for the money back
select t_assert(
  (request_balance_withdrawal(300, '01012345678') ->> 'ok')::boolean,
  'the customer asks for part of it back');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 700,
  'the money leaves the balance when he asks, so it cannot also be spent');
select t_assert(
  (select status from customer_balance_withdrawals
    where user_id = 'fc281000-0000-4000-8000-000000000002') = 'requested',
  'and the request is waiting for Ali');
select t_assert(
  t_fails_281($q$select request_balance_withdrawal(800, '01012345678')$q$, '22023'),
  'a request larger than the balance is refused');
select t_assert(
  t_fails_281($q$select request_balance_withdrawal(100, '0101234')$q$, '22023'),
  'a number that is not a wallet number is refused');
select t_assert(
  (select count(*) from customer_balance_withdrawals
    where user_id = 'fc281000-0000-4000-8000-000000000002') = 1,
  'and neither refusal wrote a request');
select t_assert(
  (request_balance_withdrawal(1, '01012345678') ->> 'ok')::boolean,
  'one piaster is a withdrawal like any other: there is no minimum');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 699,
  'and one piaster leaves the balance the same way three hundred did');

-- 5. the admin sees who, how much, where, and when
select t_as_authenticated('fc281000-0000-4000-8000-000000000001');
select t_assert(
  (select count(*) from jsonb_array_elements(admin_balance_withdrawals() -> 'rows')) = 2,
  'both requests are on the admin list');
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_balance_withdrawals() -> 'rows') x
           where (x.value ->> 'amountPiasters')::bigint = 300
             and (x.value ->> 'destination') = '01012345678'
             and (x.value ->> 'customerName') = 'T281 Customer'
             and (x.value ->> 'hoursWaiting') is not null),
  'with the customer, the amount, the number and how long he has waited');
select t_assert(
  (admin_balance_withdrawal_sent((select id from customer_balance_withdrawals
                                   where amount_piasters = 300)) ->> 'ok')::boolean,
  'marking one sent');
select t_assert(
  (admin_balance_withdrawal_sent((select id from customer_balance_withdrawals
                                   where amount_piasters = 300)) ->> 'already')::boolean,
  'a second click says already and moves nothing');
select t_assert(
  (select count(*) from jsonb_array_elements(admin_balance_withdrawals() -> 'rows')) = 1,
  'and it leaves the open list');

-- 6. a request that cannot be sent puts the money back
select t_as_authenticated('fc281000-0000-4000-8000-000000000002');
select t_assert(
  t_fails_281($q$select admin_balance_withdrawals()$q$, '42501'),
  'a customer cannot read the admin list');
select t_as_authenticated('fc281000-0000-4000-8000-000000000001');
select t_assert(
  (admin_balance_withdrawal_cancel((select id from customer_balance_withdrawals
                                     where amount_piasters = 1), 'the number was closed') ->> 'ok')::boolean,
  'the admin cancels a request that could not be sent');
reset role;
select t_assert(
  (select customer_balance_piasters('fc281000-0000-4000-8000-000000000002')) = 700,
  'and the money returns to the balance');
select t_as_authenticated('fc281000-0000-4000-8000-000000000001');
select t_assert(
  (select status from customer_balance_withdrawals where amount_piasters = 1) = 'cancelled',
  'the request stays on the record as cancelled, with its reason');
select t_assert(
  t_fails_281($q$select admin_balance_withdrawal_sent(
                 (select id from customer_balance_withdrawals where amount_piasters = 1))$q$, '22023'),
  'and a cancelled request cannot then be marked sent');
reset role;
rollback;
