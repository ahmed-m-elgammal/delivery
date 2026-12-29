-- 0379: a refused part takes its own money off the total the customer sees.
--
-- The bug this file proves: the vendor's reject wrote one order_events row and
-- nothing else, so orders.total_payable kept the number the order was placed
-- with, and the tracking screen printed it. In a two-shop order one refused bag
-- left the full total on the card while the rider collected less at the door.
--
-- Runs as the authenticated role. Rolls back, creates no temp tables. Ids use
-- the f7c1 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '3' where key = 'max_vendors_per_cart';

insert into auth.users (id) values
  ('f7c10000-0000-4000-8000-000000000001'),
  ('f7c10000-0000-4000-8000-000000000002'),
  ('f7c10000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, is_flagged) values
  ('f7c10000-0000-4000-8000-000000000001', 'google', true, false), -- customer
  ('f7c10000-0000-4000-8000-000000000002', 'google', true, false), -- vendor staff
  ('f7c10000-0000-4000-8000-000000000003', 'google', true, false); -- rider
insert into user_roles (user_id, role, status) values
  ('f7c10000-0000-4000-8000-000000000002', 'vendor_staff', 'approved'),
  ('f7c10000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('f7c10000-0000-4000-8000-000000000003');
insert into addresses (id, user_id, line, phone, location) values
  ('f7c1a000-0000-4000-8000-000000000001', 'f7c10000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f7c1b000-0000-4000-8000-00000000000a', 'market', 'ap379-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('f7c1b000-0000-4000-8000-00000000000b', 'market', 'ap379-b', '{"en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('f7c1c000-0000-4000-8000-00000000000a', 'f7c1b000-0000-4000-8000-00000000000a', 'main', 20),
  ('f7c1c000-0000-4000-8000-00000000000b', 'f7c1b000-0000-4000-8000-00000000000b', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00'
    from (values ('f7c1c000-0000-4000-8000-00000000000a'::uuid),
                 ('f7c1c000-0000-4000-8000-00000000000b'::uuid)) b(id),
         generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('f7c1b000-0000-4000-8000-00000000000a', 'f7c10000-0000-4000-8000-000000000002'),
  ('f7c1b000-0000-4000-8000-00000000000b', 'f7c10000-0000-4000-8000-000000000002');
-- both dishes need the kitchen, so neither part is accepted and claimable at
-- placement (0119) and no rider is anywhere near these orders
insert into items (id, vendor_id, name, needs_preparation) values
  ('f7c1d000-0000-4000-8000-000000000001', 'f7c1b000-0000-4000-8000-00000000000a', '{"ar": "كشري"}', true),
  ('f7c1d000-0000-4000-8000-000000000011', 'f7c1b000-0000-4000-8000-00000000000b', '{"ar": "فول"}', true);
insert into item_variants (id, item_id, label, price) values
  ('f7c1e000-0000-4000-8000-000000000001', 'f7c1d000-0000-4000-8000-000000000001', '{}', 6000),
  ('f7c1e000-0000-4000-8000-000000000011', 'f7c1d000-0000-4000-8000-000000000011', '{}', 4000);
insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('TEN379', 'platform', 'products', 'percent', 10,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');

create temp table o379 (label text primary key, id uuid);
grant all on o379 to authenticated;
create temp table before379 (label text primary key, total bigint, fee bigint, disc bigint);
grant all on before379 to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000001"}', false);
insert into o379 select 'plain', place_order('f7c1a000-0000-4000-8000-000000000001',
  '[{"variant_id": "f7c1e000-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "f7c1e000-0000-4000-8000-000000000011", "quantity": 1}]'::jsonb,
  null, 'delivery', 'k379-plain', null, null);
insert into o379 select 'promo', place_order('f7c1a000-0000-4000-8000-000000000001',
  '[{"variant_id": "f7c1e000-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "f7c1e000-0000-4000-8000-000000000011", "quantity": 1}]'::jsonb,
  'TEN379', 'delivery', 'k379-promo', null, null);
reset role;

-- A. before anything is refused, the rule and the placement agree. This is the
-- promo check: an order the promo priced must recompute to the very number the
-- promo left, or the first refusal on a discounted order would move the total
-- by the wrong amount.
select t_assert(
  order_total_after_refusal((select id from o379 where label = 'plain'))
    = (select total_payable from orders where id = (select id from o379 where label = 'plain')),
  '0379: with nothing refused the rule is the total the order was placed with');
select t_assert(
  order_total_after_refusal((select id from o379 where label = 'promo'))
    = (select total_payable from orders where id = (select id from o379 where label = 'promo')),
  '0379: a promo order recomputes to the total the promo priced');
select t_assert(
  (select total_payable from orders where id = (select id from o379 where label = 'promo'))
    < (select total_payable from orders where id = (select id from o379 where label = 'plain')),
  '0379: the promo order is the discounted one, so the check above is worth making');

insert into before379
  select o.label, ord.total_payable, ord.delivery_fee_total,
         coalesce(ord.delivery_discount, 0)
    from o379 o join orders ord on ord.id = o.id;

-- B. one of the two shops refuses its bag
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000002"}', false);
select vendor_order_action(p.id, 'reject', null)
  from order_parts p
 where p.order_id = (select id from o379 where label = 'plain')
   and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000a';
reset role;

-- the refused part's own money is what the customer no longer owes: its items
-- minus the shares booked on it, the same figure 0105 hands the rider
select t_assert(
  (select total_payable from orders where id = (select id from o379 where label = 'plain'))
    = (select b.total - (p.items_total - coalesce(p.vendor_discount, 0) - coalesce(p.promo_discount, 0))
         from before379 b, order_parts p
        where b.label = 'plain'
          and p.order_id = (select id from o379 where label = 'plain')
          and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000a'),
  '0379: one refused bag comes off the total');
select t_assert(
  (select total_payable from orders where id = (select id from o379 where label = 'plain'))
    = (select (p.items_total - coalesce(p.vendor_discount, 0) - coalesce(p.promo_discount, 0))
              + b.fee - b.disc
         from before379 b, order_parts p
        where b.label = 'plain'
          and p.order_id = (select id from o379 where label = 'plain')
          and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000b'),
  '0379: what is left is the other shop''s food plus the delivery that still has to happen');

-- a refusal never cancels the rest of the order (0099 keeps that decision to the
-- status machine, not to this file)
select t_assert(
  (select count(*) from order_parts p
    where p.order_id = (select id from o379 where label = 'plain')
      and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000b'
      and p.status_code = 'placed') = 1,
  '0379: the other shop''s bag is untouched and still placed');

-- C. the second shop refuses too: nothing is left to pay, and the delivery fee
-- goes with the food because there is no door left to come to
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000002"}', false);
select vendor_order_action(p.id, 'reject', null)
  from order_parts p
 where p.order_id = (select id from o379 where label = 'plain')
   and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000b';
reset role;

select t_assert(
  (select total_payable from orders where id = (select id from o379 where label = 'plain')) = 0,
  '0379: two refused bags leave nothing to pay at the door');

-- D. the promo order keeps the same rule: refusing its first bag takes that
-- bag's own discounted money off, not its list price
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000002"}', false);
select vendor_order_action(p.id, 'reject', null)
  from order_parts p
 where p.order_id = (select id from o379 where label = 'promo')
   and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000a';
reset role;

select t_assert(
  (select total_payable from orders where id = (select id from o379 where label = 'promo'))
    = (select (p.items_total - coalesce(p.vendor_discount, 0) - coalesce(p.promo_discount, 0))
              + b.fee - b.disc
         from before379 b, order_parts p
        where b.label = 'promo'
          and p.order_id = (select id from o379 where label = 'promo')
          and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000b'),
  '0379: a discounted order lands on the same rule as a full-price one');
select t_assert(
  (select total_payable from orders where id = (select id from o379 where label = 'promo')) > 0,
  '0379: the discounted order still owes for the bag that is still coming');

-- E. the rule applied a second time to the same refused part is the number it
-- already set. This is the case a subtraction gets wrong: running it again
-- would take that part's money off a total that had already lost it, and the
-- customer would owe less than the food costs. A snapshot reads the parts still
-- standing and lands on the same figure. The status machine makes a second
-- refused event impossible - both steps are terminal - so the property is
-- stated at the rule, with the ending part named as the trigger names it.
select t_assert(
  order_total_after_refusal(
    (select id from o379 where label = 'promo'),
    (select p.id from order_parts p
      where p.order_id = (select id from o379 where label = 'promo')
        and p.vendor_id = 'f7c1b000-0000-4000-8000-00000000000a'))
    = (select total_payable from orders where id = (select id from o379 where label = 'promo')),
  '0379: the rule run again on the same refused part does not take its money twice');

-- F. the other door: a refusal recorded through order_part_outcome (0214), which
-- is how a rider, an admin or the customer refuses a bag at the door. The order
-- is built by hand here so the part can be on its way to a rider, which is the
-- state that door needs.
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('{"commission_pct": 20}', 'f7c1f000-0000-4000-8000-000000000001',
        'f7c10000-0000-4000-8000-000000000001', 10000, 2500, 12500, 'Street 1', '01000000001');
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                         rider_id, commission_pct, fulfilment, status_code)
values ('f7c1f000-0000-4000-8000-000000000011', 'f7c1f000-0000-4000-8000-000000000001',
        'f7c1b000-0000-4000-8000-00000000000a', 'f7c1c000-0000-4000-8000-00000000000a',
        'delivery_platform', 6000, 'f7c10000-0000-4000-8000-000000000003', 20, 'delivery', 'on_the_way'),
       ('f7c1f000-0000-4000-8000-000000000012', 'f7c1f000-0000-4000-8000-000000000001',
        'f7c1b000-0000-4000-8000-00000000000b', 'f7c1c000-0000-4000-8000-00000000000b',
        'delivery_platform', 4000, null, 20, 'delivery', 'accepted');
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('f7c1f000-0000-4000-8000-000000000011', 'f7c1d000-0000-4000-8000-000000000001',
   '{"en": "Koshary"}', 1, 6000, 6000),
  ('f7c1f000-0000-4000-8000-000000000012', 'f7c1d000-0000-4000-8000-000000000011',
   '{"en": "Foul"}', 1, 4000, 4000);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000003"}', false);
select order_part_outcome('f7c1f000-0000-4000-8000-000000000011', 'refused', 'wrong_item');
reset role;

select t_assert(
  (select total_payable from orders where id = 'f7c1f000-0000-4000-8000-000000000001') = 6500,
  '0379: a refusal through order_part_outcome drops the total too');
select t_assert(
  (select status_code from order_parts where id = 'f7c1f000-0000-4000-8000-000000000012') = 'accepted',
  '0379: the bag that is still coming keeps its step');

-- G. a pickup order: there is no delivery fee to drop, and the rule still counts
-- only the food that is still coming
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('{"commission_pct": 20}', 'f7c1f000-0000-4000-8000-000000000002',
        'f7c10000-0000-4000-8000-000000000001', 10000, 0, 10000, 'Counter', '01000000001');
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                         commission_pct, fulfilment, status_code)
values ('f7c1f000-0000-4000-8000-000000000021', 'f7c1f000-0000-4000-8000-000000000002',
        'f7c1b000-0000-4000-8000-00000000000a', 'f7c1c000-0000-4000-8000-00000000000a',
        'pickup', 6000, 20, 'pickup', 'placed'),
       ('f7c1f000-0000-4000-8000-000000000022', 'f7c1f000-0000-4000-8000-000000000002',
        'f7c1b000-0000-4000-8000-00000000000b', 'f7c1c000-0000-4000-8000-00000000000b',
        'pickup', 4000, 20, 'pickup', 'placed');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000002"}', false);
select vendor_order_action('f7c1f000-0000-4000-8000-000000000021', 'reject', null);
reset role;

select t_assert(
  (select total_payable from orders where id = 'f7c1f000-0000-4000-8000-000000000002') = 4000,
  '0379: a pickup order keeps only the food still at the counter');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7c10000-0000-4000-8000-000000000002"}', false);
select vendor_order_action('f7c1f000-0000-4000-8000-000000000022', 'reject', null);
reset role;

select t_assert(
  (select total_payable from orders where id = 'f7c1f000-0000-4000-8000-000000000002') = 0,
  '0379: nothing left at the counter, nothing to pay');

rollback;
