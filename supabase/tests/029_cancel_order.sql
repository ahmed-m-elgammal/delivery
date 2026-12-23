-- 0036: cancel_order. Whole order only, inside cancel_window_min or until the
-- vendor accepts, whichever comes first (rules-v1 6.1, Q20). Runs as the
-- authenticated role. Rolls back. Flat fee mode, so no PostGIS needed.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';

insert into auth.users (id) values
  ('ea000000-0000-4000-8000-000000000001'), ('ea000000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, is_blocked) values
  ('ea000000-0000-4000-8000-000000000001', 'google', true, false),  -- customer
  ('ea000000-0000-4000-8000-000000000002', 'google', true, false);  -- another customer
insert into addresses (id, user_id, line, phone, location) values
  ('eaa00000-0000-4000-8000-000000000001', 'ea000000-0000-4000-8000-000000000001', 'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('eaa00000-0000-4000-8000-000000000002', 'ea000000-0000-4000-8000-000000000002', 'B street', '01000000002', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('eb000000-0000-4000-8000-00000000000a', 'restaurant', 'co-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('eb000000-0000-4000-8000-00000000000b', 'restaurant', 'co-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'co-%';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'co-%';
insert into items (id, vendor_id, name) values
  ('ec000000-0000-4000-8000-00000000000a', 'eb000000-0000-4000-8000-00000000000a', '{"ar": "ط"}'),
  ('ec000000-0000-4000-8000-00000000000b', 'eb000000-0000-4000-8000-00000000000b', '{"ar": "ع"}');
insert into item_variants (id, item_id, label, price) values
  ('ed000000-0000-4000-8000-00000000000a', 'ec000000-0000-4000-8000-00000000000a', '{}', 10000),
  ('ed000000-0000-4000-8000-00000000000b', 'ec000000-0000-4000-8000-00000000000b', '{}', 8000);

create or replace function t_co(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_co(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ea000000-0000-4000-8000-000000000001"}', false);

drop table if exists made; -- single-session runner: 028 leaves its temp table
create temp table made (id uuid);
grant all on made to authenticated;
create temp table ledger_before as select count(*) as n from ledger_entries;
grant all on ledger_before to authenticated;

-- inside the window: the order, its parts and its lines all end cancelled
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 2}]');
select t_assert((select cancellable_until > now() from order_parts where order_id = (select id from made)),
  'the cancel window is open at placement');
select t_assert(t_co(format($q$select cancel_order(%L, 'changed my mind')$q$, (select id from made))) = 'ok',
  'a fresh order can be cancelled');
select t_assert((select derived_status from orders where id = (select id from made)) = 'cancelled',
  'the order status is cancelled');
select t_assert((select cancelled_at is not null from orders where id = (select id from made)),
  'the order is stamped with the cancel time');
select t_assert((select cancel_reason from orders where id = (select id from made)) = 'changed my mind',
  'the reason is kept');
select t_assert((select status_code from order_parts where order_id = (select id from made)) = 'cancelled',
  'the part is cancelled');
select t_assert((select count(*) from order_items
                  where part_id in (select id from order_parts where order_id = (select id from made))
                    and cancelled_at is null) = 0,
  'no line is left looking active');
select t_assert((select count(*) from order_events
                  where order_id = (select id from made) and status_code = 'cancelled'
                    and actor_role = 'system' and actor_id = 'ea000000-0000-4000-8000-000000000001') = 1,
  'the cancel is one event, recorded as the system acting for the customer');
select t_assert((select meta ->> 'requested_by' from order_events
                  where order_id = (select id from made) and status_code = 'cancelled')
                = 'ea000000-0000-4000-8000-000000000001',
  'the event says who asked');
select t_assert((select meta ->> 'source' from order_events
                  where order_id = (select id from made) and status_code = 'cancelled') = 'cancel_order',
  'and where the request came from');
select t_assert((select count(*) from ledger_entries) = (select n from ledger_before),
  'cash on delivery: a cancel moves no money');

-- cancelling twice is refused, and the first answer stands
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:already_cancelled',
  'a cancelled order cannot be cancelled again');
select t_assert((select cancel_reason from orders where id = (select id from made)) = 'changed my mind',
  'the second attempt did not overwrite the reason');

-- the window closed: the customer is late even though no vendor accepted
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 1}]');
reset role;
update order_parts set cancellable_until = now() - interval '1 minute'
 where order_id = (select id from made);
set role authenticated;
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:window_closed',
  'five minutes passed: no cancel');
select t_assert((select cancelled_at is null from orders where id = (select id from made)),
  'and the order is untouched');

-- the vendor accepted first: whichever comes first wins
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 1}]');
reset role;
insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
select order_id, id, 'accepted', null, 'vendor_staff' from order_parts where order_id = (select id from made);
set role authenticated;
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:vendor_accepted',
  'an accepted order cannot be cancelled even inside the five minutes');

-- two vendors, one accepted: the customer can still cancel everything (Q20)
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "ed000000-0000-4000-8000-00000000000b", "quantity": 1}]');
reset role;
insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
select p.order_id, p.id, 'accepted', null, 'vendor_staff' from order_parts p
 where p.order_id = (select id from made)
   and p.vendor_id = 'eb000000-0000-4000-8000-00000000000a';
set role authenticated;
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'ok',
  'one vendor accepted, the other has not: still cancellable');
select t_assert((select count(*) from order_parts
                  where order_id = (select id from made) and status_code = 'cancelled') = 2,
  'both parts are cancelled, not just the one that had not accepted');
select t_assert((select derived_status from orders where id = (select id from made)) = 'cancelled',
  'the whole order is cancelled');

-- two vendors, both accepted: out of time
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "ed000000-0000-4000-8000-00000000000b", "quantity": 1}]');
reset role;
insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
select p.order_id, p.id, 'accepted', null, 'vendor_staff' from order_parts p
 where p.order_id = (select id from made);
set role authenticated;
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:vendor_accepted',
  'every vendor accepted: no cancel');

-- an order that already finished cannot be cancelled
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 1}]');
reset role;
insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
select p.order_id, p.id, 'delivered', null, 'rider' from order_parts p where p.order_id = (select id from made);
set role authenticated;
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:not_cancellable',
  'a delivered order cannot be cancelled');

-- a reason longer than 200 characters is refused, and nothing is cancelled
truncate made;
insert into made select place_order('eaa00000-0000-4000-8000-000000000001',
  '[{"variant_id": "ed000000-0000-4000-8000-00000000000a", "quantity": 1}]');
select t_assert(t_co(format($q$select cancel_order(%L, %L)$q$, (select id from made), repeat('x', 201))) = 'cancel_order:reason_too_long',
  'a 201 character reason is refused');
select t_assert((select cancelled_at is null from orders where id = (select id from made)),
  'and the order is still live');

-- someone else's order is not found, and a guest cannot call it at all
select set_config('request.jwt.claims', '{"sub":"ea000000-0000-4000-8000-000000000002"}', false);
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:order_not_found',
  'another customer''s order is not found');
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_co(format($q$select cancel_order(%L)$q$, (select id from made))) = 'cancel_order:not_signed_in',
  'no session');
reset role;

-- grants: a guest cannot cancel, a signed-in customer can
select t_assert(not has_function_privilege('anon', 'cancel_order(uuid, text)', 'execute'), 'anon cannot cancel');
select t_assert(has_function_privilege('authenticated', 'cancel_order(uuid, text)', 'execute'), 'signed-in users can');
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
