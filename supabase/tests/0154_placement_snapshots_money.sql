-- Money is frozen at placement. A placed order's fee, its commission rate, the
-- money a vendor is owed and what the rider earns all come from the settings as
-- they were when the customer ordered: an admin edit afterwards moves the next
-- order, never one already placed.
--
-- Nothing asserted that. 028_place_order.sql checks the snapshot equals the
-- setting at placement, and every file that changes a fee or commission setting
-- (0105, 0147, 0150, 079) changes it before it places. So a place_order that
-- read the setting at read time, or a ledger that fell back to the setting
-- instead of the order's snapshot, would move a vendor's money on an unrelated
-- dashboard edit and nothing would go red.
--
-- Runs as the authenticated role where the app does. Rolls back. Flat fee mode,
-- no PostGIS.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = '25' where key = 'commission_pct';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '3' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';

-- customer, rider, one owner per vendor
insert into auth.users (id) values
  ('fb540000-0000-4000-8000-000000000001'),  -- customer
  ('fb545000-0000-4000-8000-000000000001'),  -- vendor A owner
  ('fb546000-0000-4000-8000-000000000001'),  -- vendor B owner
  ('fb547000-0000-4000-8000-000000000001');  -- rider
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged) values
  ('fb540000-0000-4000-8000-000000000001', 'google', true, false, false),
  ('fb545000-0000-4000-8000-000000000001', 'google', true, false, false),
  ('fb546000-0000-4000-8000-000000000001', 'google', true, false, false),
  ('fb547000-0000-4000-8000-000000000001', 'google', true, false, false);
insert into user_roles (user_id, role, status) values
  ('fb547000-0000-4000-8000-000000000001', 'rider', 'approved');
insert into riders (user_id, is_online) values ('fb547000-0000-4000-8000-000000000001', true);

insert into addresses (id, user_id, line, phone, location) values
  ('fb541000-0000-4000-8000-000000000001', 'fb540000-0000-4000-8000-000000000001', 'One street',
   '01000000012', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb542000-0000-4000-8000-00000000000a', 'restaurant', 'sn-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('fb542000-0000-4000-8000-00000000000b', 'restaurant', 'sn-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'sn-%';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'sn-%';
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb542000-0000-4000-8000-00000000000a', 'fb545000-0000-4000-8000-000000000001', 'owner'),
  ('fb542000-0000-4000-8000-00000000000b', 'fb546000-0000-4000-8000-000000000001', 'owner');
insert into items (id, vendor_id, name, is_available) values
  ('fb543000-0000-4000-8000-00000000000a', 'fb542000-0000-4000-8000-00000000000a', '{"ar": "بيتزا"}', true),
  ('fb543000-0000-4000-8000-00000000000b', 'fb542000-0000-4000-8000-00000000000b', '{"ar": "برجر"}', true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('fb544000-0000-4000-8000-00000000000a', 'fb543000-0000-4000-8000-00000000000a', '{"ar": "وسط"}', 10000, true),
  ('fb544000-0000-4000-8000-00000000000b', 'fb543000-0000-4000-8000-00000000000b', '{}', 8000, true);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb540000-0000-4000-8000-000000000001"}', false);

-- one order, two vendors, at the settings above
create temp table snap_placed (id uuid);
grant all on snap_placed to authenticated;
insert into snap_placed select place_order('fb541000-0000-4000-8000-000000000001',
  '[{"variant_id": "fb544000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "fb544000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);

select t_assert((select delivery_fee_total from orders where id = (select id from snap_placed)) = 3125,
  'placed at the old settings: 2500 + 25% = 3125');
select t_assert((select total_payable from orders where id = (select id from snap_placed)) = 21125,
  'placed at the old settings: 18000 items + 3125 fee');
select t_assert((select bool_and(commission_pct = 25)
                   from order_parts where order_id = (select id from snap_placed)),
  'both parts carry the 25% commission they were priced at');
select t_assert((select sum(delivery_fee_step) from order_parts where order_id = (select id from snap_placed)) = 3125,
  'the parts carry the 3125 between them');

-- the admin edits three settings the order was priced from
reset role;
update settings set value = '20' where key = 'commission_pct';
update settings set value = '3000' where key = 'base_delivery_fee';
update settings set value = '50' where key = 'extra_vendor_fee_pct';
set role authenticated;

-- the placed order does not move
select t_assert((select delivery_fee_total from orders where id = (select id from snap_placed)) = 3125,
  'after the settings changed, the placed order still owes 3125 in fees');
select t_assert((select total_payable from orders where id = (select id from snap_placed)) = 21125,
  'after the settings changed, the placed order still totals 21125');
select t_assert((select bool_and(commission_pct = 25)
                   from order_parts where order_id = (select id from snap_placed)),
  'after the settings changed, the parts still carry 25%, not the new 20%');
select t_assert((select sum(delivery_fee_step) from order_parts where order_id = (select id from snap_placed)) = 3125,
  'after the settings changed, the parts still carry the 3125 they were priced at');

-- the order is carried, after the settings changed: the money written now has
-- to come from the order, not from the settings in force today
select set_config('request.jwt.claims', '{"sub":"fb545000-0000-4000-8000-000000000001"}', false);
select vendor_order_action((select id from order_parts where order_id = (select id from snap_placed)
                             and vendor_id = 'fb542000-0000-4000-8000-00000000000a'), 'accept', 20);
select vendor_order_action((select id from order_parts where order_id = (select id from snap_placed)
                             and vendor_id = 'fb542000-0000-4000-8000-00000000000a'), 'ready');
select set_config('request.jwt.claims', '{"sub":"fb546000-0000-4000-8000-000000000001"}', false);
select vendor_order_action((select id from order_parts where order_id = (select id from snap_placed)
                             and vendor_id = 'fb542000-0000-4000-8000-00000000000b'), 'accept', 20);
select vendor_order_action((select id from order_parts where order_id = (select id from snap_placed)
                             and vendor_id = 'fb542000-0000-4000-8000-00000000000b'), 'ready');

select set_config('request.jwt.claims', '{"sub":"fb547000-0000-4000-8000-000000000001"}', false);
create temp table claimed as select rider_claim((select id from snap_placed)) as j;
grant all on claimed to authenticated;
select t_assert((select jsonb_array_length(j -> 'parts') from claimed) = 2,
  'one claim takes both bags of the order');

create temp table snap_pa (id uuid);
grant all on snap_pa to authenticated;
insert into snap_pa select id from order_parts where order_id = (select id from snap_placed)
  and vendor_id = 'fb542000-0000-4000-8000-00000000000a';
select rider_order_action((select id from snap_pa), 'picked_up');
select rider_order_action((select id from snap_pa), 'on_the_way');
select rider_order_action((select id from snap_pa), 'delivered');
create temp table snap_pb (id uuid);
grant all on snap_pb to authenticated;
insert into snap_pb select id from order_parts where order_id = (select id from snap_placed)
  and vendor_id = 'fb542000-0000-4000-8000-00000000000b';
select rider_order_action((select id from snap_pb), 'picked_up');
select rider_order_action((select id from snap_pb), 'on_the_way');
select rider_order_action((select id from snap_pb), 'delivered');

-- the money rows are owner-side bookkeeping, so read them as the owner
reset role;

-- 25% of the placed 3125 is 781; the 20% in force at delivery would give 625
select t_assert((select amount from ledger_entries
                  where order_id = (select id from snap_placed) and entry_type = 'platform_fee') = 781,
  'the platform fee is 25% of the placed fee (781), not the 625 the 20% in force at delivery would give');
select t_assert((select amount from ledger_entries
                  where order_id = (select id from snap_placed) and entry_type = 'vendor_food_due'
                    and account_id = 'fb542000-0000-4000-8000-00000000000a') = 10000,
  'vendor A is owed its 10000 of food');
select t_assert((select amount from ledger_entries
                  where order_id = (select id from snap_placed) and entry_type = 'vendor_food_due'
                    and account_id = 'fb542000-0000-4000-8000-00000000000b') = 8000,
  'vendor B is owed its 8000 of food');
select t_assert((select sum(amount) from ledger_entries
                  where order_id = (select id from snap_placed) and entry_type = 'rider_earning') = -2344,
  'the rider earns the placed fee minus the placed commission (3125 - 781 = 2344)');

-- the vendor's statement reads the same number, and keeps reading it when the
-- commission moves again. money_statement is admin-only (0059 revokes it from
-- customers), so both reads run as the owner.
create temp table snap_before as
  select coalesce(sum((e ->> 'amount')::bigint), 0) as net
    from jsonb_array_elements(money_statement('vendor', 'fb542000-0000-4000-8000-00000000000a', 100, null)) e;
grant all on snap_before to authenticated;
select t_assert((select net from snap_before) = 10000, 'vendor A''s statement shows 10000 owed');
update settings set value = '10' where key = 'commission_pct';
select t_assert(
  (select coalesce(sum((e ->> 'amount')::bigint), 0)
     from jsonb_array_elements(money_statement('vendor', 'fb542000-0000-4000-8000-00000000000a', 100, null)) e)
  = (select net from snap_before),
  'a second commission change leaves vendor A''s statement where it was');

-- a new order takes the new settings: the snapshot is a snapshot, not a
-- settings ignore
set role authenticated;
select set_config('request.jwt.claims', '{"sub": "fb540000-0000-4000-8000-000000000001"}', false);
create temp table snap_later (id uuid);
grant all on snap_later to authenticated;
insert into snap_later select place_order('fb541000-0000-4000-8000-000000000001',
  '[{"variant_id": "fb544000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "fb544000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);
select t_assert((select delivery_fee_total from orders where id = (select id from snap_later)) = 4500,
  'an order placed after the change pays 3000 + 50% = 4500');
select t_assert((select bool_and(commission_pct = 10)
                   from order_parts where order_id = (select id from snap_later)),
  'and its parts snapshot the 10% in force now');
select t_assert((select total_payable from orders where id = (select id from snap_later)) = 22500,
  'and it totals 18000 + 4500');

-- the two orders stand apart: the older one is still at its own numbers
select t_assert((select delivery_fee_total from orders where id = (select id from snap_placed)) = 3125
                and (select delivery_fee_total from orders where id = (select id from snap_later)) = 4500,
  'the two orders hold their own fees at the same time');

-- the single-session runner: leave the role as this file found it
reset role;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '2500'::jsonb where key = 'base_delivery_fee';
update settings set value = '25'::jsonb where key = 'commission_pct';
update settings set value = '25'::jsonb where key = 'extra_vendor_fee_pct';
rollback;
