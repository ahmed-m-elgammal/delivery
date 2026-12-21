-- 0045: pickup orders. No address, no fee, no commission, the pickup flow, and
-- the delivery path unchanged behind the default argument. Runs as the
-- authenticated role. Rolls back. Flat fee mode, so no PostGIS needed.
-- the single-session runner can hand this file the role the previous test
-- left set; this test needs the owner for its fixtures.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';
update settings set value = 'false' where key = 'pickup_multi_vendor_enabled';

insert into auth.users (id) values ('fb000000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('fb000000-0000-4000-8000-000000000001', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('f9a00000-0000-4000-8000-000000000001', 'fb000000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f9b00000-0000-4000-8000-00000000000a', 'restaurant', 'pu-a', '{"ar": "أ"}', 'active', 'platform_riders'),
  ('f9b00000-0000-4000-8000-00000000000b', 'restaurant', 'pu-b', '{"ar": "ب"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'pu-%';
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'pu-%';
insert into items (id, vendor_id, name) values
  ('f9c00000-0000-4000-8000-00000000000a', 'f9b00000-0000-4000-8000-00000000000a', '{"ar": "بيتزا"}'),
  ('f9c00000-0000-4000-8000-00000000000b', 'f9b00000-0000-4000-8000-00000000000b', '{"ar": "برجر"}');
insert into item_variants (id, item_id, label, price) values
  ('f9d00000-0000-4000-8000-00000000000a', 'f9c00000-0000-4000-8000-00000000000a', '{}', 10000),
  ('f9d00000-0000-4000-8000-00000000000b', 'f9c00000-0000-4000-8000-00000000000b', '{}', 8000);

create or replace function t_po_038(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_po_038(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb000000-0000-4000-8000-000000000001"}', false);

drop table if exists made; -- single-session runner: 028 and 029 leave theirs
create temp table made (id uuid);
grant all on made to authenticated;
insert into made select place_order(
  null,
  '[{"variant_id": "f9d00000-0000-4000-8000-00000000000a", "quantity": 2}]'::jsonb,
  null, 'pickup');
select t_assert((select items_total from orders where id = (select id from made)) = 20000,
  'pickup still prices the items from the catalog');
select t_assert((select delivery_fee_total from orders where id = (select id from made)) = 0,
  'a pickup order has no delivery fee');
select t_assert((select total_payable from orders where id = (select id from made)) = 20000,
  'a pickup total is the items alone');
select t_assert((select fee_formula is null from orders where id = (select id from made)),
  'no fee formula is recorded for a pickup order');
select t_assert((select address_id is null and address_line is null
                   from orders where id = (select id from made)),
  'a pickup order carries no address');
select t_assert((select fulfilment from order_parts where order_id = (select id from made)) = 'pickup',
  'the part is a pickup part');
select t_assert((select flow_code from order_parts where order_id = (select id from made)) = 'pickup',
  'the part runs the pickup flow');
select t_assert((select status_code from order_parts where order_id = (select id from made)) = 'placed',
  'a pickup part starts placed');
select t_assert((select commission_pct is null from order_parts where order_id = (select id from made)),
  'pickup pays no commission');
select t_assert((select delivery_fee_step from order_parts where order_id = (select id from made)) = 0,
  'no fee step on a pickup part');
select t_assert((select delivery_mode is null from order_parts where order_id = (select id from made)),
  'a pickup part has no delivery mode');
select t_assert((select derived_status from orders where id = (select id from made)) = 'placed',
  'derived status is placed');
select t_assert((select count(*) from order_events where order_id = (select id from made)
                  and status_code = 'placed' and actor_role = 'system') = 1,
  'the first event is written');
select t_assert((select cancellable_until > now() from order_parts where order_id = (select id from made)),
  'the same 5-minute cancel window applies (Q35)');
select t_assert((select count(*) from ledger_entries where order_id = (select id from made)) = 0,
  'pickup writes no ledger entries');

select t_assert(t_po_038($q$select place_order(null, '[{"variant_id": "f9d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:address_not_found',
  'a delivery order with no address is still refused');
truncate made;
insert into made select place_order(
  'f9a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f9d00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb);
select t_assert((select delivery_fee_total from orders where id = (select id from made)) = 2500,
  'a delivery order still pays the base fee');
select t_assert((select fulfilment from order_parts where order_id = (select id from made)) = 'delivery',
  'the default fulfilment is delivery');

select t_assert(t_po_038($q$select place_order(null, '[{"variant_id": "f9d00000-0000-4000-8000-00000000000a", "quantity": 1}]', null, 'drone')$q$) = 'place_order:invalid_fulfilment',
  'an unknown fulfilment is refused');
select t_assert(t_po_038($q$select place_order(null, '[{"variant_id": "f9d00000-0000-4000-8000-00000000000a", "quantity": 1}, {"variant_id": "f9d00000-0000-4000-8000-00000000000b", "quantity": 1}]', null, 'pickup')$q$) = 'place_order:pickup_one_vendor',
  'Q37: pickup is single-vendor while the setting is off');

-- settings are written as the owner: a customer cannot (0018)
reset role;
update settings set value = 'true' where key = 'pickup_multi_vendor_enabled';
select t_assert((select value from settings where key = 'pickup_multi_vendor_enabled') = 'true'::jsonb,
  'the pickup multi-vendor setting was written');
set role authenticated;
select t_assert(t_po_038($q$select place_order(null, '[{"variant_id": "f9d00000-0000-4000-8000-00000000000a", "quantity": 1}, {"variant_id": "f9d00000-0000-4000-8000-00000000000b", "quantity": 1}]', null, 'pickup')$q$) = 'ok',
  'with the setting on, a multi-vendor pickup is allowed');
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
