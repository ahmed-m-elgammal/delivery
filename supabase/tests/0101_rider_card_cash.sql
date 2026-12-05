-- 0101: the card names the cash when it can, and says nothing when it cannot.
--
-- Three cases, in the order they can happen:
--   1. two parts of one order are in flight and the fee is not ledgered: no
--      card names a total, because whichever part is delivered first carries it
--      (0028). Both cards still carry their own exact food cash and the
--      order's fee as its own field.
--   2. one part is delivered: the fee is ledgered on it, so the other part's
--      card names its own cash and the fee is not offered again.
--   3. the first part is cancelled after pickup, then the second is delivered:
--      the fee is not ledgered by a cancelled part, so the second part's card
--      carries its cash plus the whole fee.
--
-- The fixture's parts sum to more than any single part on purpose: an
-- implementation that takes the first part, or the largest part, or every part
-- fails here instead of passing on a one-part order.
-- Runs as the authenticated role. Rolls back. Ids use the fa01 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 rider A, 3 rider B
insert into auth.users (id) values
  ('fa010000-0000-4000-8000-000000000001'), ('fa010000-0000-4000-8000-000000000002'),
  ('fa010000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fa010000-0000-4000-8000-000000000001', 'google', true, 'Customer One', '01000001001'),
  ('fa010000-0000-4000-8000-000000000002', 'google', true, 'Rider A', '01000001002'),
  ('fa010000-0000-4000-8000-000000000003', 'google', true, 'Rider B', '01000001003');
insert into user_roles (user_id, role, status) values
  ('fa010000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fa010000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fa011000-0000-4000-8000-00000000000a', 'restaurant', 'rd-0101', '{"ar": "أ", "en": "Vendor A"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fa012000-0000-4000-8000-00000000000a', 'fa011000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 1', array['0222222222']);

-- order 1: parts 10000 + 5000 = 15000, fee 3125. No part is the whole order.
-- order 2: parts 4000 + 3000 = 7000, fee 2000.
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fa013000-0000-4000-8000-000000000001', 'fa010000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 15000, 3125, 0, 18125),
  ('fa013000-0000-4000-8000-000000000002', 'fa010000-0000-4000-8000-000000000001',
   '13 Nile St', '01099999998', 7000, 2000, 0, 9000);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at, is_held,
                         commission_pct) values
  ('fa014000-0000-4000-8000-000000000001', 'fa013000-0000-4000-8000-000000000001',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 10000, 0, 0,
   'fa010000-0000-4000-8000-000000000002', now() - interval '10 minutes', false, 20),
  ('fa014000-0000-4000-8000-000000000002', 'fa013000-0000-4000-8000-000000000001',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 5000, 0, 0,
   'fa010000-0000-4000-8000-000000000003', now(), false, 20),
  ('fa014000-0000-4000-8000-000000000003', 'fa013000-0000-4000-8000-000000000002',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 4000, 0, 0,
   'fa010000-0000-4000-8000-000000000002', now(), false, 20),
  ('fa014000-0000-4000-8000-000000000004', 'fa013000-0000-4000-8000-000000000002',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 3000, 0, 0,
   'fa010000-0000-4000-8000-000000000003', now(), false, 20);

-- ===== 1. two parts in flight, fee not ledgered =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000002"}', false);
create temp table c_a as select rider_card_json('fa014000-0000-4000-8000-000000000001') as j;
grant all on c_a to authenticated;
select t_assert((select j -> 'cash_to_collect_piasters' from c_a) = 'null'::jsonb,
  'two parts in flight: no total, not 13125 (this part plus fee) and not 8125 (the other part plus fee)');
select t_assert((select (j ->> 'cash_piasters')::int from c_a) = 10000,
  'the part''s own food cash is still exact');
select t_assert((select (j ->> 'delivery_fee_piasters')::int from c_a) = 3125,
  'the fee stays the order''s own field');
select t_assert((select (j ->> 'delivery_fee_collected')::boolean from c_a) = false,
  'the fee is not collected yet');
select t_assert((select (j ->> 'other_parts_in_flight')::boolean from c_a),
  'the second part counts as in flight');
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000003"}', false);
create temp table c_b as select rider_card_json('fa014000-0000-4000-8000-000000000002') as j;
grant all on c_b to authenticated;
select t_assert((select j -> 'cash_to_collect_piasters' from c_b) = 'null'::jsonb,
  'the other part is not told a total either: no card can name the fee carrier');
select t_assert((select (j ->> 'cash_piasters')::int from c_b) = 5000, 'the other part''s food cash');

-- ===== 2. one part delivered: the fee is ledgered on it, and not offered again =====
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000002"}', false);
select rider_order_action('fa014000-0000-4000-8000-000000000001', 'picked_up');
select rider_order_action('fa014000-0000-4000-8000-000000000001', 'on_the_way');
select rider_order_action('fa014000-0000-4000-8000-000000000001', 'delivered');
reset role;
select t_assert((select sum(amount) from ledger_entries
                  where part_id = 'fa014000-0000-4000-8000-000000000001'
                    and entry_type = 'cash_collected') = 13125,
  'the delivered part''s rider collected its food plus the whole fee, 10000 + 3125');
select t_assert((select count(*) from ledger_entries
                  where order_id = 'fa013000-0000-4000-8000-000000000001'
                    and entry_type = 'platform_fee') = 1,
  'the fee is ledgered once for the order');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000003"}', false);
create temp table c_b2 as select rider_card_json('fa014000-0000-4000-8000-000000000002') as j;
grant all on c_b2 to authenticated;
select t_assert((select (j ->> 'cash_to_collect_piasters')::int from c_b2) = 5000,
  'the second card names its own cash, not its cash plus the fee again');
select t_assert((select (j ->> 'delivery_fee_collected')::boolean from c_b2),
  'the fee reads collected on the other part too');
select t_assert(not (select (j ->> 'other_parts_in_flight')::boolean from c_b2),
  'nothing else is in flight');

-- ===== 3. cancelled after pickup, then the second part is delivered =====
-- part one is picked up, then cancelled: a cancelled part writes no fee
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000002"}', false);
select rider_order_action('fa014000-0000-4000-8000-000000000003', 'picked_up');
reset role;
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fa013000-0000-4000-8000-000000000002', 'fa014000-0000-4000-8000-000000000003',
   'cancelled', 'admin');
select t_assert(not order_fee_ledgered('fa013000-0000-4000-8000-000000000002'),
  'a cancelled part does not ledger the fee');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000003"}', false);
create temp table c_b3 as select rider_card_json('fa014000-0000-4000-8000-000000000004') as j;
grant all on c_b3 to authenticated;
select t_assert(not (select (j ->> 'other_parts_in_flight')::boolean from c_b3),
  'the cancelled part is not in flight');
select t_assert((select (j ->> 'cash_to_collect_piasters')::int from c_b3) = 5000,
  'the fee moved to the only part left to deliver: 3000 + 2000');
select rider_order_action('fa014000-0000-4000-8000-000000000004', 'picked_up');
select rider_order_action('fa014000-0000-4000-8000-000000000004', 'on_the_way');
select rider_order_action('fa014000-0000-4000-8000-000000000004', 'delivered');
reset role;
select t_assert((select sum(amount) from ledger_entries
                  where part_id = 'fa014000-0000-4000-8000-000000000004'
                    and entry_type = 'cash_collected') = 5000,
  'the second part''s rider collected its food plus the fee the cancelled part never took');
select t_assert((select count(*) from ledger_entries
                  where order_id = 'fa013000-0000-4000-8000-000000000002'
                    and entry_type = 'platform_fee') = 1,
  'still one fee for the order');
rollback;
