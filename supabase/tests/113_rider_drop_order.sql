-- 0155: a rider hands a job back before he picks it up.
-- Holds down: the drop opens from placed, accepted, preparing and ready, and is
-- refused from picked_up, on_the_way and delivered, from an order that has a
-- ledger row, on somebody else's bag, on a bag nobody holds, on a cancelled bag
-- and on an unknown id; it releases every bag the rider holds on the order in one
-- call; a ready bag goes back in the pool and another rider can take it; his cap
-- drops; no money, no status event and no push is written; the dispatch offer is
-- marked declined; and the vendor's reject window (0150) reopens on the bag he
-- handed back. The two real races - a drop against a picked_up, and two riders
-- for the returned order - live in tools/test_drop_concurrency.sh.
-- Runs as the authenticated role, rolls back. Ids use the fd11 prefix.
reset role;
begin;

create or replace function t_drop_113(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- 1 customer, 2 A (online, carries things), 3 B (online, carries nothing),
-- 4 vendor staff, 5 a plain user, 6 D (online, holds nothing), 7 C (offline,
-- carries the one bag that is not A's)
insert into auth.users (id)
  select ('fd110000-0000-4000-8000-00000000000' || i)::uuid from generate_series(1, 7) i;
insert into users (id, auth_provider, profile_complete, display_name, phone)
  select ('fd110000-0000-4000-8000-00000000000' || i)::uuid, 'google', true,
         case i when 1 then 'Drop Customer' else 'Person ' || i end, '0100000000' || i
    from generate_series(1, 7) i;
insert into user_roles (user_id, role, status) values
  ('fd110000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fd110000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fd110000-0000-4000-8000-000000000004', 'vendor_staff', 'approved'),
  ('fd110000-0000-4000-8000-000000000006', 'rider', 'approved'),
  ('fd110000-0000-4000-8000-000000000007', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd111000-0000-4000-8000-00000000000a', 'restaurant', 'drop-v',
   '{"ar": "مطعم", "en": "Drop Vendor"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fd112000-0000-4000-8000-00000000000a', 'fd111000-0000-4000-8000-00000000000a',
   'Main', 'Main St', array['0222222222'], ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendor_staff (vendor_id, user_id) values
  ('fd111000-0000-4000-8000-00000000000a', 'fd110000-0000-4000-8000-000000000004');
insert into riders (user_id, is_online, vendor_id) values
  ('fd110000-0000-4000-8000-000000000002', true, null),
  ('fd110000-0000-4000-8000-000000000003', true, null),
  ('fd110000-0000-4000-8000-000000000006', true, null),
  ('fd110000-0000-4000-8000-000000000007', false, null);

-- one order per case, numbered 1 to d
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable)
  select ('fd113000-0000-4000-8000-0000000000' || lpad(to_hex(i), 2, '0'))::uuid,
         'fd110000-0000-4000-8000-000000000001', '12 Nile St', '01099999999',
         3000, 3125, 0, 6125
    from generate_series(1, 13) i;
update orders set items_total = 6000, total_payable = 9125
 where id = 'fd113000-0000-4000-8000-000000000001';

-- 1 two bags, both A's at ready (the 0133 shape), 2 placed, 3 accepted,
-- 4 preparing, 5 picked_up, 6 on_the_way, 7 delivered, 8 ready but the fee is
-- already ledgered, 9 C's bag, a in the pool, b cancelled, c the reject window,
-- d in the pool and A holds nothing of it
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct,
                         needs_preparation)
  select ('fd114000-0000-4000-8000-0000000000' || lpad(to_hex(n), 2, '0'))::uuid,
         ('fd113000-0000-4000-8000-0000000000' || lpad(to_hex(o), 2, '0'))::uuid,
         'fd111000-0000-4000-8000-00000000000a', 'fd112000-0000-4000-8000-00000000000a',
         'delivery_platform', 'platform_riders', 'delivery', status, cash, 0, 0,
         rider, now(), 20, prep
    from (values
      (1,  1, 'ready',     3000, 'fd110000-0000-4000-8000-000000000002'::uuid, true),
      (2,  1, 'ready',     3000, 'fd110000-0000-4000-8000-000000000002', true),
      (3,  2, 'placed',    3000, 'fd110000-0000-4000-8000-000000000002', true),
      (4,  3, 'accepted',  3000, 'fd110000-0000-4000-8000-000000000002', false),
      (5,  4, 'preparing', 3000, 'fd110000-0000-4000-8000-000000000002', true),
      (6,  5, 'picked_up', 3000, 'fd110000-0000-4000-8000-000000000002', true),
      (7,  6, 'on_the_way',3000, 'fd110000-0000-4000-8000-000000000002', true),
      (8,  7, 'delivered', 3000, 'fd110000-0000-4000-8000-000000000002', true),
      (9,  8, 'ready',     3000, 'fd110000-0000-4000-8000-000000000002', true),
      (10, 9, 'ready',     3000, 'fd110000-0000-4000-8000-000000000007', true),
      (11, 10, 'ready',    3000, null, true),
      (12, 11, 'cancelled',3000, 'fd110000-0000-4000-8000-000000000002', true),
      (13, 12, 'ready',    3000, 'fd110000-0000-4000-8000-000000000002', true),
      (14, 13, 'ready',    3000, null, true)
    ) t(n, o, status, cash, rider, prep);
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('fd114000-0000-4000-8000-000000000001', '{"ar": "كشري", "en": "Koshari"}', 2, 1500, 3000),
  ('fd114000-0000-4000-8000-000000000002', '{"ar": "كشري", "en": "Koshari"}', 2, 1500, 3000);
-- order 8 was delivered: its fee is written, so its bag is past the line even
-- though the bag itself still reads ready
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type,
                            amount, note)
values ('platform', 'fd111000-0000-4000-8000-00000000000a',
        'fd113000-0000-4000-8000-000000000008',
        'fd114000-0000-4000-8000-000000000009', 'platform_fee', 600, 'test fixture');
-- the accepted offers rider_claim leaves behind, one per bag A carries
insert into dispatch_offers (part_id, rider_id, answer, answered_at)
  select p.id, p.rider_id, 'accepted', now()
    from order_parts p
   where p.rider_id = 'fd110000-0000-4000-8000-000000000002'
     and p.id::text like 'fd114000%';

-- the order's derived status is written by the triggers on a real event; the
-- fixtures insert rows straight in, so whatever it reads now is what a drop
-- must leave alone
create temp table pre_113 as
  select id, derived_status from orders where id::text like 'fd113000%';

select t_assert((select count(*) from order_parts
                  where rider_id = 'fd110000-0000-4000-8000-000000000002'
                    and status_code in ('placed', 'accepted', 'preparing', 'ready')) = 7,
  'A starts carrying seven bags that are still before pickup');
select t_assert(rider_active_claim_count('fd110000-0000-4000-8000-000000000002') = 8,
  'and the cap counts eight open orders on him');

-- ===== two bags, one call, from the first bag's screen =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000002"}', false);
create temp table drop1 as select rider_drop_order('fd114000-0000-4000-8000-000000000001') as j;
select t_assert((select j ->> 'returned_to_pool' from drop1)::boolean,
  'a ready bag is back in the pool the moment he hands it back');
select t_assert((select jsonb_array_length(j -> 'parts') from drop1) = 2,
  'one call released both bags of the order');
select t_assert((select j ->> 'number' from drop1) like 'MK-%', 'and it answers the order code');
-- a second tap on the same screen is not a second drop
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000001')$q$)
  = 'rider_order:not_your_order', 'a second drop of the same order is refused');
reset role;

select t_assert((select count(*) from order_parts
                  where order_id = 'fd113000-0000-4000-8000-000000000001'
                    and rider_id is null) = 2, 'both bags carry no rider now');
select t_assert((select count(*) from order_parts
                  where order_id = 'fd113000-0000-4000-8000-000000000001'
                    and part_waiting_for_rider(fulfilment, delivery_mode, status_code,
                                               rider_id, is_held)) = 2,
  'and both are waiting for a rider, which is what the pool reads');
select t_assert((select count(*) from dispatch_offers
                  where part_id in ('fd114000-0000-4000-8000-000000000001',
                                    'fd114000-0000-4000-8000-000000000002')
                    and answer = 'accepted') = 0,
  'no accepted offer row still says he took them');
select t_assert((select count(*) from dispatch_offers
                  where part_id in ('fd114000-0000-4000-8000-000000000001',
                                    'fd114000-0000-4000-8000-000000000002')
                    and answer = 'declined'
                    and rider_id = 'fd110000-0000-4000-8000-000000000002') = 2,
  'both say declined, by him');
select t_assert((select count(*) from audit_log
                  where action = 'rider_drop'
                    and row_id in ('fd114000-0000-4000-8000-000000000001',
                                   'fd114000-0000-4000-8000-000000000002')
                    and actor_id = 'fd110000-0000-4000-8000-000000000002') = 2,
  'and one audit row per bag, naming him');
select t_assert((select count(*) from ledger_entries where order_id::text like 'fd113000%') = 1,
  'the only ledger row is the fixture''s: a drop moves no money');
select t_assert((select count(*) from order_events where part_id::text like 'fd114000%') = 0,
  'a drop is not a status change, so it writes no event');
select t_assert((select count(*) from notifications
                  where part_id::text like 'fd114000%'
                    and type <> 'vendor_new_order') = 0,
  'and no push: 0149 fires on a rider arriving, not on one handing the job back');
select t_assert((select o.derived_status from orders o
                  where o.id = 'fd113000-0000-4000-8000-000000000001')
  is not distinct from (select p.derived_status from pre_113 p
                         where p.id = 'fd113000-0000-4000-8000-000000000001'),
  'the customer''s order reads exactly what it read before the drop');
select t_assert((select count(*) from orders o join pre_113 p on p.id = o.id
                  where o.derived_status is distinct from p.derived_status) = 0,
  'no order of this fixture changed its status at all');

-- ===== every status the rule opens, and every one it refuses =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000002"}', false);
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000003')$q$)
  = 'ok', 'placed is before pickup, so it drops');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000004')$q$)
  = 'ok', 'accepted drops: the sealed bag the system accepted');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000005')$q$)
  = 'ok', 'preparing drops');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000006')$q$)
  = 'rider_order:after_pickup', 'picked_up does not: the food is in his hands');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000007')$q$)
  = 'rider_order:after_pickup', 'on_the_way does not');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000008')$q$)
  = 'rider_order:after_pickup', 'delivered does not');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000009')$q$)
  = 'rider_order:after_pickup',
  'a ready bag on an order with a ledger row does not: the fee is written');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000a')$q$)
  = 'rider_order:not_your_order', 'somebody else''s bag answers like an unknown one');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000b')$q$)
  = 'rider_order:not_your_order', 'a bag in the pool that nobody holds is not his to drop');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000c')$q$)
  = 'rider_order:not_your_order', 'a cancelled bag is not open any more');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000e')$q$)
  = 'rider_order:not_your_order', 'an order he carries nothing of is not his');
select t_assert(t_drop_113($q$select rider_drop_order('fd11ffff-0000-4000-8000-0000000000ff')$q$)
  = 'rider_order:not_your_order', 'an unknown id cannot be probed');
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000d',
    repeat('x', 201))$q$) = 'rider_order:invalid_reason',
  'a reason over 200 characters is refused before anything moves');
reset role;

select t_assert((select rider_id from order_parts
                  where id = 'fd114000-0000-4000-8000-000000000006')
  = 'fd110000-0000-4000-8000-000000000002', 'the refused bag is still his');
select t_assert((select rider_id from order_parts
                  where id = 'fd114000-0000-4000-8000-00000000000a')
  = 'fd110000-0000-4000-8000-000000000007', 'and C still carries his');
select t_assert((select count(*) from audit_log
                  where action = 'rider_drop'
                    and row_id = 'fd114000-0000-4000-8000-00000000000d') = 0,
  'the refused drop wrote nothing');

-- ===== not a rider at all, and a rider who carries nothing =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000005"}', false);
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-000000000006')$q$)
  = 'rider_order:not_a_rider', 'a plain user is refused before anything is read');
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000006"}', false);
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000a')$q$)
  = 'rider_order:not_your_order', 'another rider carrying nothing of it is refused too');
reset role;

-- ===== his cap drops, and the pool takes the order back =====
-- the count is an internal helper: 0109 grants it to nobody, so it is read as
-- the owner here and the claim below runs as the rider
reset role;
select t_assert(rider_active_claim_count('fd110000-0000-4000-8000-000000000002') = 4,
  'the dropped orders are off his cap: four left, the ones past pickup and the cancelled one');
-- B carries nothing, so the cap of one is free for the order that came back
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000003"}', false);
select t_assert((select count(*) from jsonb_array_elements(rider_pool() -> 'orders') e
                  where e ->> 'order_id' = 'fd113000-0000-4000-8000-000000000001') = 1,
  'the handed-back order is in B''s pool');
select t_assert(t_drop_113($q$select rider_claim('fd113000-0000-4000-8000-000000000001')$q$) = 'ok',
  'and B can claim it');
reset role;
select t_assert((select count(*) from order_parts
                  where order_id = 'fd113000-0000-4000-8000-000000000001'
                    and rider_id = 'fd110000-0000-4000-8000-000000000003') = 2,
  'B carries both bags, not one');
select t_assert((select count(*) from order_parts
                  where order_id = 'fd113000-0000-4000-8000-000000000001'
                    and rider_id = 'fd110000-0000-4000-8000-000000000002') = 0,
  'and A carries none of it');
select t_assert((select count(*) from dispatch_offers
                  where part_id = 'fd114000-0000-4000-8000-000000000001'
                    and answer = 'accepted'
                    and rider_id = 'fd110000-0000-4000-8000-000000000003') = 1,
  'the claim left B''s accepted offer on the bag, the shape it always leaves');

-- ===== the vendor's reject window (0150) was closed, and reopens =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000004"}', false);
select t_assert(t_drop_113($q$select vendor_order_action('fd114000-0000-4000-8000-00000000000d', 'reject')$q$)
  = 'vendor_order:rider_assigned', 'with a rider on the bag the kitchen cannot reject it');
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000002"}', false);
select t_assert(t_drop_113($q$select rider_drop_order('fd114000-0000-4000-8000-00000000000d',
    'the shop was shut')$q$) = 'ok', 'he hands it back, and says why');
reset role;
select t_assert((select diff ->> 'reason' from audit_log
                  where action = 'rider_drop'
                    and row_id = 'fd114000-0000-4000-8000-00000000000d') = 'the shop was shut',
  'the reason is in the trail the admin audit page reads');
select t_assert((select count(*) from order_parts
                  where order_id = 'fd113000-0000-4000-8000-00000000000c'
                    and part_waiting_for_rider(fulfilment, delivery_mode, status_code,
                                               rider_id, is_held)) = 1,
  'the bag is nobody''s and waiting again');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd110000-0000-4000-8000-000000000004"}', false);
select t_assert(t_drop_113($q$select vendor_order_action('fd114000-0000-4000-8000-00000000000d', 'reject')$q$)
  = 'ok', 'and the kitchen may reject it again, which is the point of 0150');
reset role;
select t_assert((select status_code from order_parts
                  where id = 'fd114000-0000-4000-8000-00000000000d') = 'rejected',
  'the rejection landed');
select t_assert((select count(*) from ledger_entries where order_id::text like 'fd113000%') = 1,
  'and after all of it the ledger still holds only the fixture''s one row');

rollback;
