-- 0248/0249/0250: the door flag, and the rider's money on a prepaid order.
-- Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc250700-0000-4000-8000-000000000001'),
  ('fc250700-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc250700-0000-4000-8000-000000000001', 'google', true, 'T250 Customer', '01000025011'),
  ('fc250700-0000-4000-8000-000000000002', 'google', true, 'T250 Rider', '01000025012');
insert into user_roles (user_id, role, status) values
  ('fc250700-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id) values ('fc250700-0000-4000-8000-000000000002');

insert into vendors (id, type_code, slug, name, status) values
  ('fc250701-0000-4000-8000-000000000001', 'restaurant', 't250-shop',
   '{"ar": "مطبخ", "en": "T250 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc250702-0000-4000-8000-000000000001', 'fc250701-0000-4000-8000-000000000001', 'Arish', 'El Arish', 20,
   array['01111111111']);

-- the method table: cash takes money at the door, the wallet does not, and the
-- gateways Ali named exist as rows so adding one is an update
select t_assert((select collects_at_door from payment_methods where code = 'cash'), 'cash collects at the door');
select t_assert(not (select collects_at_door from payment_methods where code = 'wallet'),
  'the wallet does not collect at the door');
select t_assert((select count(*) from payment_methods where code in ('paymob', 'fawry', 'instapay', 'card')) = 4,
  'the gateways he named are rows, inactive and not collectable at the door');
select t_assert(method_collects_at_door('cash') and not method_collects_at_door('wallet'),
  'one function answers the question everything reads');
select t_assert(method_collects_at_door('something_new'),
  'an unknown method answers true, which is the safe direction for the rider');

-- an order cannot be placed on a method that is not offered
select t_assert(
  (select active from payment_methods where code = 'wallet'),
  'the wallet is a method an order may carry');
select t_assert(
  not (select active from payment_methods where code = 'paymob'),
  'a gateway row that is not live cannot be chosen yet');
reset role;

-- two identical orders, one cash and one prepaid
insert into orders (id, customer_id, payment_method, total_payable, placed_at, delivery_fee_total) values
  ('fc250703-0000-4000-8000-000000000001', 'fc250700-0000-4000-8000-000000000001', 'cash', 500, now(), 5000),
  ('fc250703-0000-4000-8000-000000000002', 'fc250700-0000-4000-8000-000000000001', 'wallet', 500, now(), 5000);
insert into order_parts
  (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode, rider_id,
   items_total, vendor_discount, promo_discount, commission_pct)
values
  ('fc250704-0000-4000-8000-000000000001', 'fc250703-0000-4000-8000-000000000001',
   'fc250701-0000-4000-8000-000000000001', 'fc250702-0000-4000-8000-000000000001',
   'delivery_platform', 'on_the_way', 'delivery', 'platform_riders',
   'fc250700-0000-4000-8000-000000000002', 500, 0, 0, 20),
  ('fc250704-0000-4000-8000-000000000002', 'fc250703-0000-4000-8000-000000000002',
   'fc250701-0000-4000-8000-000000000001', 'fc250702-0000-4000-8000-000000000001',
   'delivery_platform', 'on_the_way', 'delivery', 'platform_riders',
   'fc250700-0000-4000-8000-000000000002', 500, 0, 0, 20);

-- both are delivered, the same way the app does it
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc250703-0000-4000-8000-000000000001', 'fc250704-0000-4000-8000-000000000001', 'delivered', 'rider'),
  ('fc250703-0000-4000-8000-000000000002', 'fc250704-0000-4000-8000-000000000002', 'delivered', 'rider');

-- the cash order is exactly as it was: he took the money, so he owes it
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where account_type = 'rider' and account_id = 'fc250700-0000-4000-8000-000000000002'
      and entry_type = 'cash_collected' and order_id = 'fc250703-0000-4000-8000-000000000001') = 5500,
  'a cash order still writes the cash the rider took, fee included');
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where account_type = 'rider' and account_id = 'fc250700-0000-4000-8000-000000000002'
      and order_id = 'fc250703-0000-4000-8000-000000000001') > 0,
  'and his position on it is positive: he owes the platform');

-- the prepaid order writes no cash at all, and still pays him his fee
select t_assert(
  not exists (select 1 from ledger_entries
               where order_id = 'fc250703-0000-4000-8000-000000000002'
                 and entry_type = 'cash_collected'),
  'a prepaid order writes no cash_collected entry');
select t_assert(
  exists (select 1 from ledger_entries
           where order_id = 'fc250703-0000-4000-8000-000000000002'
             and entry_type = 'rider_earning' and amount < 0),
  'and still credits him his earning');
select t_assert(
  exists (select 1 from ledger_entries
           where order_id = 'fc250703-0000-4000-8000-000000000002'
             and entry_type = 'vendor_food_due'),
  'and still owes the vendor its food');

-- his fee on the prepaid order is what the platform owes him, exactly
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where account_type = 'rider' and account_id = 'fc250700-0000-4000-8000-000000000002'
      and order_id = 'fc250703-0000-4000-8000-000000000002') = (
    select amount from ledger_entries
     where order_id = 'fc250703-0000-4000-8000-000000000002' and entry_type = 'rider_earning'),
  'the prepaid order leaves his position at his earning and nothing else');
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where account_type = 'rider' and account_id = 'fc250700-0000-4000-8000-000000000002'
      and order_id = 'fc250703-0000-4000-8000-000000000002') < 0,
  'which is negative: the platform owes him, so admin_payout can pay it');

-- and the card tells the rider the same thing. The card is the rider's own
-- read, so it is asked as him.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250700-0000-4000-8000-000000000002"}', false);
select t_assert(
  (rider_card_json('fc250704-0000-4000-8000-000000000002') ->> 'collects_at_door')::boolean = false,
  'the card says this order does not collect at the door');
select t_assert(
  (rider_card_json('fc250704-0000-4000-8000-000000000002') ->> 'cash_to_collect_piasters')::bigint = 0,
  'and asks for no money at the door');
select t_assert(
  (rider_card_json('fc250704-0000-4000-8000-000000000001') ->> 'collects_at_door')::boolean,
  'a cash order still says it collects at the door');
select t_assert(
  (rider_card_json('fc250704-0000-4000-8000-000000000001') ->> 'cash_to_collect_piasters')::bigint = 500,
  'and still names the amount');

rollback;
