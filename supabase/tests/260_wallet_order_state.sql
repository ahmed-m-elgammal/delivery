-- 0260/0264: an order that takes a wallet payment stops collecting at the door.
--
-- The query the reviewer called the proof: place an order through place_order,
-- pay it by wallet, and read the rider's card. Before 0260 the card still said
-- collects_at_door true with the full amount, and the customer paid twice.
-- Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
-- flat fee mode, like 028: the numbers below are the ones place_order computes
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = null where key = 'delivery_range_km';
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc256000-0000-4000-8000-000000000001'),
  ('fc256000-0000-4000-8000-000000000002'),
  ('fc256000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc256000-0000-4000-8000-000000000001', 'google', true, 'T256 Customer', '01000027001'),
  ('fc256000-0000-4000-8000-000000000002', 'google', true, 'T256 Rider', '01000027002'),
  ('fc256000-0000-4000-8000-000000000003', 'google', true, 'T256 Admin', '01000027003');
insert into user_roles (user_id, role, status) values
  ('fc256000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc256000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id) values ('fc256000-0000-4000-8000-000000000002');
insert into addresses (id, user_id, line, phone, location) values
  ('fc256100-0000-4000-8000-000000000001', 'fc256000-0000-4000-8000-000000000001',
   'A street', '01000027001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc256200-0000-4000-8000-000000000001', 'restaurant', 't256-shop',
   '{"ar": "مطبخ", "en": "T256 Kitchen"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc256300-0000-4000-8000-000000000001', 'fc256200-0000-4000-8000-000000000001',
   'Arish', 'El Arish', 20, array['01111111111']);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fc256300-0000-4000-8000-000000000001', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into items (id, vendor_id, name) values
  ('fc256400-0000-4000-8000-000000000001', 'fc256200-0000-4000-8000-000000000001',
   '{"ar": "طبق", "en": "Dish"}');
insert into item_variants (id, item_id, label, price) values
  ('fc256500-0000-4000-8000-000000000001', 'fc256400-0000-4000-8000-000000000001',
   '{"ar": "عادي", "en": "Regular"}', 5000);

create or replace function t_fails_251(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_251(text, text) to authenticated;

-- 1. the order the customer actually placed
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000001"}', false);
create temp table t251_order on commit drop as
  select place_order('fc256100-0000-4000-8000-000000000001',
                     '[{"variant_id": "fc256500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
                     null, 'delivery') as id;
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert((select payment_method from orders where id = (select id from t251_order)) = 'cash',
  'a freshly placed order is a cash order: nothing at placement chooses the wallet');
select t_assert((select count(*) from order_parts where order_id = (select id from t251_order)) = 1,
  'and it has one part, which is what the rider card is built from');

-- the customer sends the money and types the code
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, sender_id, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parsed_balance_piasters, parse_status)
values
  ('fc256600-0000-4000-8000-000000000001', 't260', 'p1', 'incoming', '01027446123', 'VodafoneCash',
   'raw one', now(), now(),
   (select total_payable from orders where id = (select id from t251_order)),
   '01010073990', '027097061350', 507, 'parsed');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment((select id from t251_order), '027097061350',
                         (select total_payable from orders where id = (select id from t251_order)))
   ->> 'status') = 'paid',
  'the code pays the order');

reset role;
select set_config('request.jwt.claims', '', true);
select t_assert(
  (select payment_method from orders where id = (select id from t251_order)) = 'wallet',
  'and the order became a wallet order at the moment the payment was declared');

-- the proof: the rider's own card. The order is placed unassigned, so the part
-- is given to the rider first, the way the claim does it.
reset role;
select set_config('request.jwt.claims', '', true);
update order_parts set rider_id = 'fc256000-0000-4000-8000-000000000002'
 where order_id = (select id from t251_order);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000002"}', false);
create temp table t251_card on commit drop as
  select rider_card_json((select id from order_parts where order_id = (select id from t251_order))) as card;
select t_assert(
  not ((select card from t251_card) ->> 'collects_at_door')::boolean,
  'the rider is told nothing is collected at the door');
select t_assert(
  ((select card from t251_card) ->> 'cash_to_collect_piasters')::bigint = 0,
  'and that he collects nothing');
select t_assert(
  ((select card from t251_card) ->> 'order_cash_piasters')::bigint = 0,
  'no cash figure for the whole order either');
select t_assert(
  ((select card from t251_card) ->> 'cash_piasters')::bigint = 0,
  'and none for the bag, which is the figure the job card reads');
select t_assert(
  ((select card from t251_card) ->> 'payment_method') = 'wallet',
  'the card names the method that paid it');

-- 2. the same payment tried again is the same payment, not a paid order
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment((select id from t251_order), '027097061350',
                         (select total_payable from orders where id = (select id from t251_order)))
   ->> 'status') = 'paid',
  'a second submit on a paid order answers paid, and is not refused as another method');

-- 3. he delivers it, and the ledger writes no cash for him to owe
reset role;
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ((select id from t251_order),
   (select id from order_parts where order_id = (select id from t251_order)), 'delivered', 'rider');
select t_assert(
  not exists (select 1 from ledger_entries
               where order_id = (select id from t251_order) and entry_type = 'cash_collected'),
  'a prepaid delivery writes no cash_collected');
select t_assert(
  exists (select 1 from ledger_entries
           where order_id = (select id from t251_order) and entry_type = 'rider_earning'),
  'and he still earns his fee, which is Ali paying him');

-- 4. a delivered, settled order cannot take a wallet payment as well
insert into orders (id, customer_id, payment_method, total_payable, placed_at, delivery_fee_total) values
  ('fc256700-0000-4000-8000-000000000001', 'fc256000-0000-4000-8000-000000000001',
   'cash', 500, now(), 5000);
insert into order_parts
  (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode, rider_id,
   items_total, vendor_discount, promo_discount, commission_pct)
values
  ('fc256800-0000-4000-8000-000000000001', 'fc256700-0000-4000-8000-000000000001',
   'fc256200-0000-4000-8000-000000000001', 'fc256300-0000-4000-8000-000000000001',
   'delivery_platform', 'on_the_way', 'delivery', 'platform_riders',
   'fc256000-0000-4000-8000-000000000002', 500, 0, 0, 20);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc256700-0000-4000-8000-000000000001', 'fc256800-0000-4000-8000-000000000001', 'delivered', 'rider');
select t_assert(
  exists (select 1 from ledger_entries
           where order_id = 'fc256700-0000-4000-8000-000000000001' and entry_type = 'cash_collected'),
  'the cash order is settled at the door, which is the state the guard reads');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment('fc256700-0000-4000-8000-000000000001', '027097061399', 500) ->> 'status') = 'closed',
  'a settled order answers closed instead of taking a second payment');
select t_assert(
  t_fails_251($q$select declare_wallet_payment('fc256700-0000-4000-8000-000000000001', '027097061399')$q$,
              '22023'),
  'and declaring a payment on it is refused');

-- 5. a wait that ran out on an order that is still live is a wait, not a death
reset role;
select set_config('request.jwt.claims', '', true);
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc256700-0000-4000-8000-000000000002', 'fc256000-0000-4000-8000-000000000001', 'cash', 300, now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode) values
  ('fc256800-0000-4000-8000-000000000002', 'fc256700-0000-4000-8000-000000000002',
   'fc256200-0000-4000-8000-000000000001', 'fc256300-0000-4000-8000-000000000001',
   'delivery_platform', 'placed', 'delivery', 'platform_riders');
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at) values
  ('fc256700-0000-4000-8000-000000000002', '027097061388', 300, 'declared', now() - interval '1 minute');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment('fc256700-0000-4000-8000-000000000002', '027097061388', 300) ->> 'status') = 'waiting',
  'an expired wait on a live order still answers waiting');
select t_assert(
  (submit_wallet_payment('fc256700-0000-4000-8000-000000000002', '027097061388', 300) ->> 'held')::boolean,
  'and says a person is holding it, because 0243 only cancels when pg_cron exists');
select t_assert(
  (select cancelled_at from orders where id = 'fc256700-0000-4000-8000-000000000002') is null,
  'the order really is still live, which is why expired would be a lie');

-- 6. the switch stops the payment, not only the message
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc256000-0000-4000-8000-000000000001"}', false);
select t_assert(
  t_fails_251($q$select submit_wallet_payment('fc256700-0000-4000-8000-000000000002', '027097061388', 300)$q$,
              '22023'),
  'with the switch off a customer cannot submit a wallet payment at all');
select t_assert(
  t_fails_251($q$select declare_wallet_payment('fc256700-0000-4000-8000-000000000002', '027097061388')$q$,
              '22023'),
  'and cannot declare one either');
rollback;
