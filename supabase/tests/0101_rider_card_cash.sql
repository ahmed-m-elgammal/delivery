-- 0101: the card names the cash when it can, and says nothing when it cannot.
--
-- Five cases, in the order they can happen:
--   1. two parts of one order are in flight and the fee is not ledgered: no
--      card names a total, because whichever part is delivered first carries it
--      (0028). Both cards still carry their own exact food cash and the
--      order's fee as its own field.
--   2. one part is delivered: the fee is ledgered on it, so the other part's
--      card names its own cash and the fee is not offered again.
--   3. the first part is cancelled after pickup, then the second is delivered:
--      the fee is not ledgered by a cancelled part, so the second part's card
--      carries its cash plus the whole fee.
--   4. a part of another fulfilment, or of another delivery mode, is in flight:
--      it must not count. Only a platform-rider delivery part can write the fee
--      (0028's loop takes that set and nothing else), so a pickup part or a
--      vendor-rider part can never carry it. Cases 1 to 3 all use two platform
--      parts, so the filter that makes this true is exercised only here.
--   5. discounts on the part and on the fee: the card's figure is the ledger's
--      figure, 10000 - 1000 - 500 + 3125 - 625, and delivering it proves it.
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
-- ===== 4. an in-flight neighbour of another fulfilment or mode never counts =====
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fa013000-0000-4000-8000-000000000003', 'fa010000-0000-4000-8000-000000000001',
   '14 Nile St', '01099999997', 15000, 3125, 0, 18125);
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code,
                         delivery_mode, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, is_held, commission_pct) values
  -- the one part that can deliver, and so the one that carries the fee
  ('fa014000-0000-4000-8000-000000000005', 'fa013000-0000-4000-8000-000000000003',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'delivery', 'delivery_platform', 'platform_riders', 'ready', 10000, 0, 0,
   'fa010000-0000-4000-8000-000000000002', now() - interval '5 minutes', false, 20),
  -- a pickup part, in flight: normal and not final, and riderless by the table's check
  ('fa014000-0000-4000-8000-000000000006', 'fa013000-0000-4000-8000-000000000003',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'pickup', 'pickup', 'platform_riders', 'ready_for_pickup', 3000, 0, 0,
   null, null, false, 20);
-- No vendor-rider part can join this order: 0027's guard_single_delivery_mode trigger
-- refuses any delivery part whose delivery_mode differs from an existing delivery part
-- of the same order, and it tests no status, so a cancelled platform part blocks it just
-- as a live one does. The state the card's `p2.delivery_mode = 'platform_riders'` clause
-- guards against is therefore unreachable by insert - the only way in is an UPDATE that
-- changes a part's delivery_mode, which no flow does - so that clause is defensive and no
-- fixture here can distinguish it. The `p2.fulfilment = 'delivery'` clause is what this
-- case pins: a pickup part in flight must not count.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000002"}', false);
create temp table c_a4 as select rider_card_json('fa014000-0000-4000-8000-000000000005') as j;
grant all on c_a4 to authenticated;
select t_assert(not (select (j ->> 'other_parts_in_flight')::boolean from c_a4),
  'a pickup part is in flight and does not count: only a platform-rider delivery part can write the fee');
select t_assert((select (j ->> 'cash_to_collect_piasters')::int from c_a4) = 13125,
  'the only part that can deliver names its food plus the whole fee, 10000 + 3125, not null');
select t_assert((select (j ->> 'cash_piasters')::int from c_a4) = 10000,
  'its own food cash is not moved by the neighbours');
select t_assert(rider_card_json('fa014000-0000-4000-8000-000000000006') is null,
  'the pickup part has no rider card to read');
reset role;

-- ===== 5. the discounts come off the card the way the ledger takes them off =====
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fa013000-0000-4000-8000-000000000004', 'fa010000-0000-4000-8000-000000000001',
   '15 Nile St', '01099999996', 10000, 3125, 625, 11000);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         status_code, items_total, vendor_discount, promo_discount,
                         rider_id, ready_at, is_held, commission_pct) values
  ('fa014000-0000-4000-8000-000000000008', 'fa013000-0000-4000-8000-000000000004',
   'fa011000-0000-4000-8000-00000000000a', 'fa012000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 10000, 1000, 500,
   'fa010000-0000-4000-8000-000000000002', now(), false, 20);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa010000-0000-4000-8000-000000000002"}', false);
create temp table c_a5 as select rider_card_json('fa014000-0000-4000-8000-000000000008') as j;
grant all on c_a5 to authenticated;
select t_assert((select (j ->> 'cash_to_collect_piasters')::int from c_a5) = 11000,
  'the part''s food less both its discounts, plus the fee less the order''s delivery discount: 10000 - 1000 - 500 + 3125 - 625');
select t_assert((select (j ->> 'cash_piasters')::int from c_a5) = 8500,
  'the part''s own cash carries the part''s discounts, 10000 - 1000 - 500');
select t_assert((select (j ->> 'delivery_fee_piasters')::int from c_a5) = 2500,
  'the fee field is the order''s fee less its own discount, 3125 - 625');
select rider_order_action('fa014000-0000-4000-8000-000000000008', 'picked_up');
select rider_order_action('fa014000-0000-4000-8000-000000000008', 'on_the_way');
select rider_order_action('fa014000-0000-4000-8000-000000000008', 'delivered');
reset role;
select t_assert((select sum(amount) from ledger_entries
                  where part_id = 'fa014000-0000-4000-8000-000000000008'
                    and entry_type = 'cash_collected') = 11000,
  'the ledger takes the same figure the card named, 11000, so the two cannot drift apart');
select t_assert((select count(*) from ledger_entries
                  where order_id = 'fa013000-0000-4000-8000-000000000004'
                    and entry_type = 'platform_fee') = 1,
  'still one fee for the order');

rollback;
