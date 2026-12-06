-- 0109 edges: the two cases that need their own fixtures, kept out of the main
-- file so neither grows past the 350-line cap.
--
-- Holds down: the order whose delivery fee is already on the ledger promises
-- the waiting bag only and names no second fee, and the shape that cannot
-- reach the pool at all (a delivered bag keeps its rider, and the pool drops
-- any order with a part that has one); and the claim takes the waiting bags
-- and leaves the ones that are not waiting where they are.
--
-- Runs after 0109 in the same session, as the suite intends: the suite is
-- cumulative, so the rows 0109 leaves are here too. Ids use the fc10 prefix.
reset role;
begin;

create or replace function t_act_edge(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- ===== the order's fee already written: the card promises food only =====
reset role;
-- (a) one bag delivered, one still waiting. A delivered part keeps its
--     rider_id, and the pool drops every order with a part that has one, so
--     this shape never reaches a rider's list. Asserted so a change to that
--     rule shows up here rather than on a rider's screen.
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  values
  ('fc103000-0000-4000-8000-00000000000b', 'fc100000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false),
  ('fc103000-0000-4000-8000-00000000000c', 'fc100000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct) values
  ('fc104000-0000-4000-8000-00000000000d', 'fc103000-0000-4000-8000-00000000000b',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'delivered', 4000, 0, 0,
   'fc100000-0000-4000-8000-000000000003', now(), 20),
  ('fc104000-0000-4000-8000-00000000000e', 'fc103000-0000-4000-8000-00000000000b',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20),
  -- (b) a refused bag and the order's refusal fee on the ledger, one bag still
  --     waiting: the shape that does reach the card with the fee already
  --     written. 0024 order_fee_ledgered reads exactly this row.
  ('fc104000-0000-4000-8000-00000000000f', 'fc103000-0000-4000-8000-00000000000c',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'cancelled', 4000, 0, 0,
   null, now(), 20),
  ('fc104000-0000-4000-8000-000000000010', 'fc103000-0000-4000-8000-00000000000c',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20);
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
  values ('customer', 'fc100000-0000-4000-8000-000000000001',
          'fc103000-0000-4000-8000-00000000000c',
          'fc104000-0000-4000-8000-00000000000f', 'refusal_fee', 3125);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000002"}', false);
select t_assert(not exists (
         select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
          where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000b'),
  'a delivered bag keeps its rider, so that order never reaches the pool');
select t_assert(exists (
         select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
          where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000c'),
  'a refused bag does not, so the order whose fee is already written is in the pool');
select t_assert(
  (select (e ->> 'cash_piasters')::int from jsonb_array_elements(rider_pool() -> 'orders') e
    where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000c') = 4000
  and (select (e ->> 'delivery_fee_collected')::boolean
         from jsonb_array_elements(rider_pool() -> 'orders') e
        where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000c'),
  'the fee is already on the ledger, so the card promises the waiting bag only and names no second fee');

-- ===== the claim takes the waiting bags and no others =====
-- The pre-checks and the expected count alone do not prove the claim's UPDATE
-- filters. Drop part_waiting_for_rider from that UPDATE and a claim on this
-- order takes both bags, comes up one short of what it expected and refuses,
-- so a test that only asserted the refusal would pass either way. This asserts
-- the bags themselves.
reset role;
insert into auth.users (id) values ('fc100000-0000-4000-8000-000000000009');
insert into users (id, auth_provider, profile_complete, display_name, phone)
  values ('fc100000-0000-4000-8000-000000000009', 'google', true, 'Rider 9', '01000000009');
insert into user_roles (user_id, role, status)
  values ('fc100000-0000-4000-8000-000000000009', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id)
  values ('fc100000-0000-4000-8000-000000000009', true, null);
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  values ('fc103000-0000-4000-8000-00000000000d', 'fc100000-0000-4000-8000-000000000001',
          '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct) values
  ('fc104000-0000-4000-8000-000000000011', 'fc103000-0000-4000-8000-00000000000d',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20),
  ('fc104000-0000-4000-8000-000000000012', 'fc103000-0000-4000-8000-00000000000d',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'delivery', 'preparing', 4000, 0, 0,
   null, now(), 20);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000009"}', false);
select t_assert(t_act_edge($q$select rider_claim('fc103000-0000-4000-8000-00000000000d')$q$) = 'ok',
  'a claim on an order with one waiting bag and one still preparing succeeds');
select t_assert((select rider_id from order_parts
                  where id = 'fc104000-0000-4000-8000-000000000011')
                = 'fc100000-0000-4000-8000-000000000009',
  'it takes the waiting bag');
select t_assert((select rider_id from order_parts
                  where id = 'fc104000-0000-4000-8000-000000000012') is null,
  'and leaves the bag that is not waiting exactly where it was');

rollback;
