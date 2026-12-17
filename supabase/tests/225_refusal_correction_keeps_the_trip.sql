-- 0225: a correction that puts the returnable food on the rider keeps his trip.
--
-- The correction's target asked whether the food the rider bears is the
-- non-returnable kind OR the returnable kind before it would let him keep the
-- earning, while the forward writer (0213:183-184) asks only about the
-- non-returnable kind. So an ordinary correction that moves the returnable food
-- to the rider suppressed the earning in the target, the delta posted +2000
-- against the rider, and his trip was gone: EGP 20 off a rider with nothing in
-- the audit but a money_moved line that reads like a correction.
--
-- What the fix must not do is remove the suppression: the rider who bears the
-- food that cannot go back is the theft case, and 0213 gives him no trip for it.
-- Both directions are asserted here.
--
-- Rolls back; ids use fc25.
reset role;
begin;

insert into auth.users (id) values
  ('fc250000-0000-4000-8000-000000000001'),
  ('fc250000-0000-4000-8000-000000000002'),
  ('fc250000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc250000-0000-4000-8000-000000000001', 'google', true, 'Admin 25', '01000025001', 'a25@test.example'),
  ('fc250000-0000-4000-8000-000000000002', 'google', true, 'Customer 25', '01000025002', 'c25@test.example'),
  ('fc250000-0000-4000-8000-000000000003', 'google', true, 'Rider 25', '01000025003', 'r25@test.example');
insert into user_roles (user_id, role, status) values
  ('fc250000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fc250000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc250000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc251000-0000-4000-8000-00000000000a', 'restaurant', 'rf25',
   '{"ar": "أ", "en": "Vendor 25"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc252000-0000-4000-8000-00000000000a', 'fc251000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000006']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc253000-0000-4000-8000-00000000000a', 'fc251000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true),
  ('fc253000-0000-4000-8000-00000000000b', 'fc251000-0000-4000-8000-00000000000a',
   '{"en": "Can"}', false);
insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('fc255000-0000-4000-8000-00000000000a', '{"commission_pct":20}',
        'fc250000-0000-4000-8000-000000000002', 9000, 2500, 11500, 'Street 1', '01000025002');
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                         rider_id, commission_pct, status_code)
values ('fc254000-0000-4000-8000-00000000000a', 'fc255000-0000-4000-8000-00000000000a',
        'fc251000-0000-4000-8000-00000000000a', 'fc252000-0000-4000-8000-00000000000a',
        'delivery_platform', 9000, 'fc250000-0000-4000-8000-000000000003', 20, 'on_the_way');
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fc254000-0000-4000-8000-00000000000a', 'fc253000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', 1, 8000, 8000),
  ('fc254000-0000-4000-8000-00000000000a', 'fc253000-0000-4000-8000-00000000000b',
   '{"en": "Can"}', 1, 1000, 1000);

create or replace function t_o25(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_o25(text) to authenticated;

-- the refusal, and the money the forward path writes for it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o25($q$select order_part_outcome('fc254000-0000-4000-8000-00000000000a',
    'refused', 'wrong_item')$q$) = 'ok', 'the rider refuses the part');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a' and entry_type = 'rider_earning') = -2000,
  'the forward path gives the rider his trip: -2000, the sign 0213 writes');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a' and account_type = 'rider') = -2000,
  'and his account on the part is the trip alone');

-- 1. the returnable food moved to the rider: he keeps the trip
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o25($q$select admin_change_outcome('fc254000-0000-4000-8000-00000000000a',
    'wrong_item', null, 'customer', 'rider')$q$) = 'ok',
  'the admin puts the returnable food on the rider');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a' and entry_type = 'rider_earning') = -2000,
  'the rider still has his trip: the correction posted nothing against the earning');
select t_assert((select amount from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a'
    and account_type = 'rider' and entry_type = 'adjustment') = 1000,
  'and he bears the 1000 of food that can go back');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a' and account_type = 'rider') = -1000,
  'his account is the trip less that food: -2000 + 1000');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a'
    and account_type = 'vendor' and entry_type = 'refusal_food_due') = 9000,
  'the vendor is still paid for both lines: 9000');
select t_assert((select count(*) from jsonb_array_elements(
    (select diff -> 'money_moved' from audit_log
      where action = 'admin_change_outcome' order by id desc limit 1)) m
  where m ->> 'entry_type' = 'rider_earning') = 0,
  'and the audit row carries no earning line: the trip was never part of the correction');

-- 2. the food that cannot go back on the rider: the trip goes, as 0213 says
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o25($q$select admin_change_outcome('fc254000-0000-4000-8000-00000000000a',
    'wrong_item', null, 'rider', 'rider')$q$) = 'ok',
  'the admin puts the food that cannot go back on the rider');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a' and entry_type = 'rider_earning') = 0,
  'now the trip is gone: the rider who bears that food earns nothing, as the forward path decides');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a' and account_type = 'rider') = 9000,
  'and he bears all the food, 9000, with no trip to set against it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc254000-0000-4000-8000-00000000000a'
    and account_type = 'vendor' and entry_type = 'refusal_food_due') = 9000,
  'the vendor is paid the same 9000 either way');
rollback;
