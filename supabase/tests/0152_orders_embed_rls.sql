-- The shape the app actually asks PostgREST for, run as the customer it is
-- signed in as: orders with order_parts, and inside each part the vendor's
-- name and the item lines, plus the status events on a single-order read
-- (packages/orders/lib/src/data/supabase_orders_gateway.dart, _orderColumns).
--
-- Every other RLS test reads one table at a time, so a policy that hides a
-- vendor row, or an embed that a policy silently empties, goes unnoticed until
-- a screen is blank. Here the embed is the assertion: the customer's own order
-- must come back with both parts, a vendor name inside each part, its item
-- lines and its events, and a stranger must still get nothing.
-- Runs as the authenticated role. Rolls back. Flat fee mode, no PostGIS.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '3' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values
  ('fb531000-0000-4000-8000-000000000001'),  -- the customer who ordered
  ('fb531000-0000-4000-8000-000000000002');  -- another customer
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged) values
  ('fb531000-0000-4000-8000-000000000001', 'google', true, false, false),
  ('fb531000-0000-4000-8000-000000000002', 'google', true, false, false);
insert into addresses (id, user_id, line, phone, location) values
  ('fb530000-0000-4000-8000-000000000001', 'fb531000-0000-4000-8000-000000000001', 'One street',
   '01000000007', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb532000-0000-4000-8000-00000000000a', 'restaurant', 'em-a', '{"ar": "أ", "en": "Alpha"}', 'active', 'platform_riders'),
  ('fb532000-0000-4000-8000-00000000000b', 'restaurant', 'em-b', '{"ar": "ب", "en": "Beta"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'em-%';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'em-%';
insert into items (id, vendor_id, name, is_available) values
  ('fb533000-0000-4000-8000-00000000000a', 'fb532000-0000-4000-8000-00000000000a', '{"ar": "بيتزا"}', true),
  ('fb533000-0000-4000-8000-00000000000b', 'fb532000-0000-4000-8000-00000000000b', '{"ar": "برجر"}', true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('fb534000-0000-4000-8000-00000000000a', 'fb533000-0000-4000-8000-00000000000a', '{"ar": "وسط"}', 10000, true),
  ('fb534000-0000-4000-8000-00000000000b', 'fb533000-0000-4000-8000-00000000000b', '{}', 8000, true);

-- the order the customer placed: two vendors, so the embed has two parts
create temp table mine (id uuid);
grant all on mine to authenticated;

-- from here on, the customer's own role: RLS applies, which is the point
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb531000-0000-4000-8000-000000000001"}', false);
insert into mine select place_order('fb530000-0000-4000-8000-000000000001',
  '[{"variant_id": "fb534000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "fb534000-0000-4000-8000-00000000000b", "quantity": 2}]'::jsonb);

-- _orderColumns, one order, as the signed-in customer. order_parts is the
-- embed, vendors(name) sits inside it, order_items inside that, and
-- order_events is the second embed the single-order read adds.
create temp table read_back as
  select jsonb_build_object(
           'id', o.id,
           'derived_status', o.derived_status,
           'placed_at', o.placed_at,
           'items_total', o.items_total,
           'delivery_fee_total', o.delivery_fee_total,
           'total_payable', o.total_payable,
           'payment_method', o.payment_method,
           'cancelled_at', o.cancelled_at,
           'cancel_reason', o.cancel_reason,
           'order_parts', (
             select jsonb_agg(jsonb_build_object(
                      'id', p.id,
                      'vendor_id', p.vendor_id,
                      'flow_code', p.flow_code,
                      'status_code', p.status_code,
                      'items_total', p.items_total,
                      'prep_time_min', p.prep_time_min,
                      'accepted_at', p.accepted_at,
                      'cancellable_until', p.cancellable_until,
                      'vendors', (select jsonb_build_object('name', v.name)
                                    from vendors v where v.id = p.vendor_id),
                      'order_items', (
                        select coalesce(jsonb_agg(jsonb_build_object(
                                 'variant_id', i.variant_id,
                                 'quantity', i.quantity,
                                 'unit_price', i.unit_price,
                                 'line_total', i.line_total)), '[]'::jsonb)
                          from order_items i where i.part_id = p.id))
               order by p.created_at, p.id)
               from order_parts p where p.order_id = o.id),
           'order_events', (
             select coalesce(jsonb_agg(jsonb_build_object(
                      'status_code', e.status_code,
                      'part_id', e.part_id,
                      'at', e.at)), '[]'::jsonb)
               from order_events e where e.order_id = o.id)
         ) as row
    from orders o
   where o.id = (select id from mine);
grant all on read_back to authenticated;

select t_assert((select row from read_back) is not null,
  'the customer can read the order it placed');

select t_assert(jsonb_array_length((select row -> 'order_parts' from read_back)) = 2,
  'both parts come back, one per vendor');

select t_assert((select bool_and(p ->> 'vendors' is not null
                                 and (p -> 'vendors' ->> 'name') is not null)
                   from jsonb_array_elements((select row -> 'order_parts' from read_back)) p),
  'the vendors(name) embed inside every part is filled, not null');

select t_assert((select bool_and(jsonb_array_length(p -> 'order_items') > 0)
                   from jsonb_array_elements((select row -> 'order_parts' from read_back)) p),
  'the order_items embed inside every part has its lines');

select t_assert((select bool_and((p -> 'items_total')::bigint = (
                   select sum((i ->> 'line_total')::bigint)
                     from jsonb_array_elements(p -> 'order_items') i))
                   from jsonb_array_elements((select row -> 'order_parts' from read_back)) p),
  'each part total is the sum of the lines the embed returned');

select t_assert((select jsonb_array_length(row -> 'order_events') from read_back) >= 2,
  'the status events come back with the order');

-- the same shape asked by another signed-in customer returns nothing
select set_config('request.jwt.claims', '{"sub":"fb531000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from orders where id = (select id from mine)) = 0,
  'another customer reads no row for an order that is not theirs');
select t_assert((select count(*) from order_parts where order_id = (select id from mine)) = 0,
  'and no part of it');
select t_assert((select count(*) from order_items where part_id in
                   (select id from order_parts where order_id = (select id from mine))) = 0,
  'and no item line');

-- the vendor is a public card: the customer can still read the vendor rows the
-- embed depends on, which is what keeps the name from going null
select set_config('request.jwt.claims', '{"sub":"fb531000-0000-4000-8000-000000000001"}', false);
select t_assert((select count(*) from vendors where slug like 'em-%') = 2,
  'the customer can read both vendors the embed names');

rollback;
