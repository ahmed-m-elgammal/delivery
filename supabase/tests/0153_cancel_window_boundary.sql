-- The cancel window, from the customer's side: how long they have, where the
-- deadline comes from, and where it stops. 029_cancel_order.sql proves the
-- refusals by moving cancellable_until by hand, so nothing asserts that
-- placement computed it from the setting in the first place, or that the
-- boundary is the boundary. A place_order edit that stops reading
-- cancel_window_min, or a cancel_order edit that closes the window early,
-- turns this file red. Runs as the authenticated role. Rolls back. Flat fee,
-- no PostGIS.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '3' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';

insert into auth.users (id) values ('ea100000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged)
values ('ea100000-0000-4000-8000-000000000001', 'google', true, false, false);
insert into addresses (id, user_id, line, phone, location) values
  ('eaa10000-0000-4000-8000-000000000001', 'ea100000-0000-4000-8000-000000000001', 'One street',
   '01000000011', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('eb100000-0000-4000-8000-00000000000a', 'restaurant', 'cw-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('eb100000-0000-4000-8000-00000000000b', 'restaurant', 'cw-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'cw-%';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'cw-%';
insert into items (id, vendor_id, name, is_available) values
  ('ec100000-0000-4000-8000-00000000000a', 'eb100000-0000-4000-8000-00000000000a', '{"ar": "ط"}', true),
  ('ec100000-0000-4000-8000-00000000000b', 'eb100000-0000-4000-8000-00000000000b', '{"ar": "ع"}', true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('ed100000-0000-4000-8000-00000000000a', 'ec100000-0000-4000-8000-00000000000a', '{}', 10000, true),
  ('ed100000-0000-4000-8000-00000000000b', 'ec100000-0000-4000-8000-00000000000b', '{}', 8000, true);

drop table if exists cw_made; create temp table cw_made (id uuid);
grant all on cw_made to authenticated;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ea100000-0000-4000-8000-000000000001"}', false);

-- one vendor: the deadline is placed_at plus the setting, not a constant
truncate cw_made;
insert into cw_made select place_order('eaa10000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed100000-0000-4000-8000-00000000000a", "quantity": 1}]');
select t_assert(
  (select abs(extract(epoch from (p.cancellable_until - o.placed_at)) - 300) <= 2
     from order_parts p join orders o on o.id = p.order_id
    where p.order_id = (select id from cw_made)),
  'a fresh part is cancellable for cancel_window_min (5 min) from placed_at');

select t_assert(
  (select count(distinct p.cancellable_until) = 1
     from order_parts p where p.order_id = (select id from cw_made)),
  'one part, one window: the deadline is the part''s, and the app reads it from there');

-- the setting is read, not hardcoded: 7 minutes moves the deadline by two
reset role;
update settings set value = '7' where key = 'cancel_window_min';
set role authenticated;
truncate cw_made;
insert into cw_made select place_order('eaa10000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed100000-0000-4000-8000-00000000000a", "quantity": 1}]');
select t_assert(
  (select abs(extract(epoch from (p.cancellable_until - o.placed_at)) - 420) <= 2
     from order_parts p join orders o on o.id = p.order_id
    where p.order_id = (select id from cw_made)),
  'with cancel_window_min at 7 the deadline is 7 minutes, so the setting is read');

reset role;
update settings set value = '5' where key = 'cancel_window_min';
set role authenticated;

-- two vendors: the tightest deadline binds the whole order
truncate cw_made;
insert into cw_made select place_order('eaa10000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed100000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "ed100000-0000-4000-8000-00000000000b", "quantity": 1}]');
reset role;
-- one part keeps its deadline, the other is already past it
update order_parts set cancellable_until = now() + interval '4 minutes'
 where order_id = (select id from cw_made)
   and vendor_id = 'eb100000-0000-4000-8000-00000000000a';
update order_parts set cancellable_until = now() - interval '1 second'
 where order_id = (select id from cw_made)
   and vendor_id = 'eb100000-0000-4000-8000-00000000000b';
set role authenticated;
select t_assert(
  t_ms(format($q$select cancel_order(%L)$q$, (select id from cw_made))) = 'cancel_order:window_closed',
  'one part past its deadline closes the whole order, even with the other open');
select t_assert((select cancelled_at is null from orders where id = (select id from cw_made)),
  'and nothing was cancelled');

-- the boundary itself: a deadline exactly now is closed (the guard is now() >= deadline)
reset role;
update order_parts set cancellable_until = now() + interval '3 seconds'
 where order_id = (select id from cw_made);
set role authenticated;
select t_assert(t_ms(format($q$select cancel_order(%L)$q$, (select id from cw_made))) = 'ok',
  'three seconds before the deadline the cancel goes through');
select t_assert((select derived_status from orders where id = (select id from cw_made)) = 'cancelled',
  'and the order is cancelled');

-- just past the deadline, on a fresh order: refused, and the order survives
truncate cw_made;
insert into cw_made select place_order('eaa10000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed100000-0000-4000-8000-00000000000a", "quantity": 1}]');
reset role;
update order_parts set cancellable_until = now() - interval '1 second'
 where order_id = (select id from cw_made);
set role authenticated;
select t_assert(t_ms(format($q$select cancel_order(%L)$q$, (select id from cw_made))) = 'cancel_order:window_closed',
  'one second past the deadline the cancel is refused');
select t_assert((select derived_status from orders where id = (select id from cw_made)) <> 'cancelled',
  'and the order is still live');

-- the single-session runner: leave the role as this file found it
reset role;
rollback;
