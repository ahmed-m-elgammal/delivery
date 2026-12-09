-- seed_2_history.sql: 111 days of orders on top of launch_seed_1.
--
-- 40,000 orders, 44,000 parts (every tenth order is a two-vendor cart, which is
-- what the multi-vendor switch turned on in 0160 lets a customer do), 110,000
-- item lines, 140,000 status events and 150,000 ledger rows. About 360 orders a
-- day for one city, with the newest 240 still open, which is the shape the
-- admin board, the vendor board and the rider pool read.
--
-- The statuses follow what the app can actually produce: terminal orders are
-- delivered or cancelled, open ones sit at placed, accepted, preparing or
-- ready. Only the ready, unclaimed platform parts are in the rider pool, and
-- only the open parts of a branch are on its board, so both paths see the rows
-- they see in production rather than a table of leftovers.
--
-- Loaded with triggers off, like launch_seed_1: the triggers write the ledger
-- and the notifications that these historical rows already account for.

begin;
set local session_replication_role = replica;

-- ------------------------------------------------------------------ orders
insert into orders (id, customer_id, address_id, placed_at, derived_status, payment_method,
                    items_total, delivery_fee_total, discount_total, total_payable,
                    out_of_range, needs_confirmation_call, address_line, address_phone,
                    delivery_discount, created_at, updated_at)
select ('d0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('c0000000-0000-0000-0000-' || lpad((1 + (g * 7) % 1500)::text, 12, '0'))::uuid,
       ('c1000000-0000-0000-0000-' || lpad((1 + (g * 7) % 1500)::text, 12, '0'))::uuid,
       now() - ((40000 - g) * interval '4 minutes'),
       case when g > 39760 then (array['placed', 'accepted', 'preparing', 'ready'])[1 + g % 4]
            when g % 100 < 94 then 'delivered' else 'cancelled' end,
       'cash',
       15000 + (g % 40) * 750,
       2500 + (g % 5) * 500,
       case when g % 17 = 0 then 1000 else 0 end,
       15000 + (g % 40) * 750 + 2500 + (g % 5) * 500 - case when g % 17 = 0 then 1000 else 0 end,
       false, false, 'Street ' || (g % 200) || ', Arish',
       '0100' || lpad((1 + (g * 7) % 1500)::text, 7, '0'), 0,
       now() - ((40000 - g) * interval '4 minutes'),
       now() - ((40000 - g) * interval '4 minutes')
  from generate_series(1, 40000) g;

-- ------------------------------------------------------------------- parts
-- one part per order, plus a second vendor's part on every tenth order
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
                         status_code, rider_id, items_total, delivery_fee_step, vendor_discount,
                         promo_discount, created_at, updated_at, is_held, accepted_at, ready_at,
                         cancellable_until)
select ('d1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('d0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f0000000-0000-0000-0000-' || lpad((1 + g % 40)::text, 12, '0'))::uuid,
       ('f1000000-0000-0000-0000-' || lpad((1 + g % 40)::text, 12, '0'))::uuid,
       'delivery',
       case when (1 + g % 40) in (4, 10, 16, 22, 28, 34) then 'own_riders' else 'platform_riders' end,
       case when (1 + g % 40) in (4, 10, 16, 22, 28, 34) then 'delivery_own_rider'
            else 'delivery_platform' end,
       o.derived_status,
       -- a delivered platform part has a rider; an open one is unclaimed until
       -- it is ready, which is what the pool query is looking for
       case when o.derived_status = 'delivered'
             and (1 + g % 40) not in (4, 10, 16, 22, 28, 34)
            then ('e0000000-0000-0000-0000-' || lpad((1 + g % 80)::text, 12, '0'))::uuid end,
       o.items_total, o.delivery_fee_total, 0, 0,
       o.placed_at, o.placed_at, false,
       case when o.derived_status in ('accepted', 'preparing', 'ready', 'delivered', 'cancelled')
            then o.placed_at + interval '90 seconds' end,
       case when o.derived_status in ('ready', 'delivered')
            then o.placed_at + interval '20 minutes' end,
       o.placed_at + interval '5 minutes'
  from generate_series(1, 40000) g
  join orders o on o.id = ('d0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid;

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
                         status_code, rider_id, items_total, delivery_fee_step, vendor_discount,
                         promo_discount, created_at, updated_at, is_held, accepted_at, ready_at,
                         cancellable_until)
select ('d1100000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('d0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f0000000-0000-0000-0000-' || lpad((1 + (g + 7) % 40)::text, 12, '0'))::uuid,
       ('f1000000-0000-0000-0000-' || lpad((1 + (g + 7) % 40)::text, 12, '0'))::uuid,
       'delivery', 'platform_riders', 'delivery_platform',
       o.derived_status,
       case when o.derived_status = 'delivered'
            then ('e0000000-0000-0000-0000-' || lpad((1 + (g + 3) % 80)::text, 12, '0'))::uuid end,
       5000 + (g % 10) * 250, 2500, 0, 0,
       o.placed_at, o.placed_at, false,
       case when o.derived_status in ('accepted', 'preparing', 'ready', 'delivered', 'cancelled')
            then o.placed_at + interval '120 seconds' end,
       case when o.derived_status in ('ready', 'delivered')
            then o.placed_at + interval '22 minutes' end,
       o.placed_at + interval '5 minutes'
  from generate_series(1, 40000) g
  join orders o on o.id = ('d0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid
 where g % 10 = 0 and g <= 39760
   and (1 + g % 40) not in (4, 10, 16, 22, 28, 34)
   and (1 + (g + 7) % 40) not in (4, 10, 16, 22, 28, 34);

-- ------------------------------------------------------------------- lines
-- one to three lines per part, priced from the catalog variant of that vendor
insert into order_items (part_id, item_id, item_name, variant_label, quantity, unit_price,
                         line_total, variant_id, created_at)
select p.id,
       iv.item_id, i.name, iv.label, l.qty, iv.price, iv.price * l.qty, iv.id, p.created_at
  from order_parts p
  join lateral generate_series(1, 1 + (abs(hashtext(p.id::text)) % 3)) l(qty) on true
  join lateral (
    select iv.* from item_variants iv join items i on i.id = iv.item_id
     where i.vendor_id = p.vendor_id
     order by iv.id
     offset (abs(hashtext(p.id::text || l.qty::text)) % 50) limit 1) iv on true
  join items i on i.id = iv.item_id
 where p.id::text like 'd1%';

-- ------------------------------------------------------------------ events
insert into order_events (order_id, part_id, status_code, actor_role, at)
select p.order_id, p.id, e.code, e.actor, p.created_at + e.after
  from order_parts p
  join orders o on o.id = p.order_id
  join lateral (
    values ('placed', 'system', interval '0'),
           ('accepted', 'vendor', interval '90 seconds'),
           ('ready', 'vendor', interval '20 minutes'),
           (case when o.derived_status = 'cancelled' then 'cancelled' else 'delivered' end,
            case when o.derived_status = 'cancelled' then 'customer' else 'rider' end,
            interval '45 minutes')
  ) e(code, actor, after) on true
 where o.derived_status in ('delivered', 'cancelled')
union all
select p.order_id, p.id, p.status_code, 'system', p.created_at
  from order_parts p
  join orders o on o.id = p.order_id
 where o.derived_status in ('placed', 'accepted', 'preparing', 'ready');

-- ------------------------------------------------------------------ ledger
-- a delivered part: the rider holds the cash and is owed the fee, the vendor is
-- owed the food, the platform took its commission. Same rows 0015 writes.
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount, created_at)
select 'rider', p.rider_id, p.order_id, p.id, 'cash_collected', o.total_payable, p.created_at
  from order_parts p join orders o on o.id = p.order_id
 where o.derived_status = 'delivered' and p.rider_id is not null
union all
select 'rider', p.rider_id, p.order_id, p.id, 'rider_earning',
       -(2000 + (abs(hashtext(p.id::text)) % 1500)), p.created_at
  from order_parts p join orders o on o.id = p.order_id
 where o.derived_status = 'delivered' and p.rider_id is not null
union all
select 'vendor', p.vendor_id, p.order_id, p.id, 'vendor_food_due', p.items_total, p.created_at
  from order_parts p join orders o on o.id = p.order_id
 where o.derived_status = 'delivered'
union all
select 'platform', 'aaaa0000-0000-0000-0000-000000000001'::uuid, o.id, null, 'platform_fee',
       (o.items_total * 25 / 100), o.placed_at
  from orders o
 where o.derived_status = 'delivered';

-- ------------------------------------------------------------- settlements
-- every rider and vendor has been settled at least once: the settlements read
-- joins the ledger balance to the last settlement per account
insert into settlements (id, account_type, account_id, amount, settled_by, settled_at, method)
select ('f9000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       'rider', ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       50000, 'aaaa0000-0000-0000-0000-000000000001'::uuid, now() - interval '3 days', 'cash'
  from generate_series(1, 80) g
union all
select ('f9000000-0000-0000-0000-' || lpad((1000 + g)::text, 12, '0'))::uuid,
       'vendor', ('f0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       200000, 'aaaa0000-0000-0000-0000-000000000001'::uuid, now() - interval '2 days', 'cash'
  from generate_series(1, 40) g;

insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id, created_at)
select s.account_type, s.account_id, 'settlement', -s.amount, s.id, s.settled_at
  from settlements s where s.id::text like 'f9000000-%';

analyze;
commit;
