-- 0035: place_order. Prices, fee and totals come from the server, never the
-- client; every guard returns its own error code. Runs as the authenticated
-- role. Rolls back. Flat fee mode (the seeded default), so no PostGIS needed.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
-- settings the assertions below depend on are set explicitly
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values
  ('f8000000-0000-4000-8000-000000000001'), ('f8000000-0000-4000-8000-000000000002'),
  ('f8000000-0000-4000-8000-000000000003'), ('f8000000-0000-4000-8000-000000000004'),
  ('f8000000-0000-4000-8000-000000000005'), ('f8000000-0000-4000-8000-000000000006');
insert into users (id, auth_provider, profile_complete, is_blocked, is_flagged) values
  ('f8000000-0000-4000-8000-000000000001', 'google', true,  false, false), -- customer
  ('f8000000-0000-4000-8000-000000000002', 'google', false, false, false), -- profile incomplete
  ('f8000000-0000-4000-8000-000000000003', 'google', true,  true,  false), -- blocked
  ('f8000000-0000-4000-8000-000000000004', 'google', true,  false, false), -- owes money
  ('f8000000-0000-4000-8000-000000000005', 'google', true,  false, true);  -- flagged
-- 000...06 is a guest: an auth user with no users row
insert into ledger_entries (account_type, account_id, entry_type, amount) values
  ('customer', 'f8000000-0000-4000-8000-000000000004', 'refusal_fee', 2500);
insert into addresses (id, user_id, line, phone, location) values
  ('f8a00000-0000-4000-8000-000000000001', 'f8000000-0000-4000-8000-000000000001', 'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('f8a00000-0000-4000-8000-000000000002', 'f8000000-0000-4000-8000-000000000002', 'B street', '01000000002', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('f8a00000-0000-4000-8000-000000000003', 'f8000000-0000-4000-8000-000000000003', 'C street', '01000000003', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('f8a00000-0000-4000-8000-000000000004', 'f8000000-0000-4000-8000-000000000004', 'D street', '01000000004', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('f8a00000-0000-4000-8000-000000000005', 'f8000000-0000-4000-8000-000000000005', 'E street', '01000000005', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into addresses (id, user_id, line, phone, location, deleted_at) values
  ('f8a00000-0000-4000-8000-00000000000d', 'f8000000-0000-4000-8000-000000000001', 'Gone', '0', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'), now());

insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('PO10', 'platform', 'products', 'percent', 10, now() - interval '1 day', now() + interval '1 day', 'active', 'platform');

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f8b00000-0000-4000-8000-00000000000a', 'restaurant', 'po-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('f8b00000-0000-4000-8000-00000000000b', 'restaurant', 'po-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders'),
  ('f8b00000-0000-4000-8000-00000000000c', 'restaurant', 'po-c', '{"ar": "ج", "en": "C"}', 'active', 'platform_riders'),
  ('f8b00000-0000-4000-8000-00000000000d', 'restaurant', 'po-draft', '{"ar": "د"}', 'draft', 'platform_riders'),
  ('f8b00000-0000-4000-8000-00000000000e', 'restaurant', 'po-own', '{"ar": "هـ"}', 'active', 'own_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  select id, 'main', 20 from vendors where slug like 'po-%';
-- every fixture vendor is open all day on every weekday, except po-closed below
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b join vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w where v.slug like 'po-%' and v.slug <> 'po-closed';
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f8b00000-0000-4000-8000-000000000011', 'restaurant', 'po-closed', '{"ar": "مقفول"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min) values ('f8b00000-0000-4000-8000-000000000011', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, (now() at time zone 'Africa/Cairo')::time + interval '2 hours', (now() at time zone 'Africa/Cairo')::time + interval '3 hours'
    from vendor_branches b cross join generate_series(0, 6) w where b.vendor_id = 'f8b00000-0000-4000-8000-000000000011';
insert into items (id, vendor_id, name) values
  ('f8c00000-0000-4000-8000-000000000011', 'f8b00000-0000-4000-8000-000000000011', '{"ar": "شاي"}');
insert into item_variants (id, item_id, label, price) values
  ('f8d00000-0000-4000-8000-000000000012', 'f8c00000-0000-4000-8000-000000000011', '{}', 1000);
insert into items (id, vendor_id, name, is_available, sold_by_weight) values
  ('f8c00000-0000-4000-8000-00000000000a', 'f8b00000-0000-4000-8000-00000000000a', '{"ar": "بيتزا"}', true, false),
  ('f8c00000-0000-4000-8000-00000000000b', 'f8b00000-0000-4000-8000-00000000000b', '{"ar": "برجر"}', true, false),
  ('f8c00000-0000-4000-8000-00000000000c', 'f8b00000-0000-4000-8000-00000000000c', '{"ar": "كبدة"}', true, false),
  ('f8c00000-0000-4000-8000-00000000000d', 'f8b00000-0000-4000-8000-00000000000d', '{"ar": "مسودة"}', true, false),
  ('f8c00000-0000-4000-8000-00000000000e', 'f8b00000-0000-4000-8000-00000000000e', '{"ar": "ملفوف"}', true, false),
  ('f8c00000-0000-4000-8000-00000000000f', 'f8b00000-0000-4000-8000-00000000000a', '{"ar": "نفد"}', false, false),
  ('f8c00000-0000-4000-8000-000000000010', 'f8b00000-0000-4000-8000-00000000000a', '{"ar": "جبنة"}', true, true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('f8d00000-0000-4000-8000-00000000000a', 'f8c00000-0000-4000-8000-00000000000a', '{"ar": "وسط"}', 10000, true),
  ('f8d00000-0000-4000-8000-0000000000aa', 'f8c00000-0000-4000-8000-00000000000a', '{"ar": "كبير"}', 14000, true),
  ('f8d00000-0000-4000-8000-00000000000b', 'f8c00000-0000-4000-8000-00000000000b', '{}', 8000, true),
  ('f8d00000-0000-4000-8000-00000000000c', 'f8c00000-0000-4000-8000-00000000000c', '{}', 6000, true),
  ('f8d00000-0000-4000-8000-00000000000d', 'f8c00000-0000-4000-8000-00000000000d', '{}', 5000, true),
  ('f8d00000-0000-4000-8000-00000000000e', 'f8c00000-0000-4000-8000-00000000000e', '{}', 4000, true),
  ('f8d00000-0000-4000-8000-00000000000f', 'f8c00000-0000-4000-8000-00000000000f', '{}', 3000, true),
  ('f8d00000-0000-4000-8000-000000000010', 'f8c00000-0000-4000-8000-000000000010', '{}', 9000, true),
  ('f8d00000-0000-4000-8000-000000000011', 'f8c00000-0000-4000-8000-00000000000a', '{"ar": "صغير"}', 7000, false);

-- returns the place_order error message for a call, or 'ok'
create or replace function t_po(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_po(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000001"}', false);

-- happy path, and a client that lies about prices gets the server's numbers
create temp table made (id uuid);
grant all on made to authenticated;
insert into made select place_order(
  'f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 2, "price": 1, "unit_price": 1, "line_total": 1, "total": 0, "note": "no onions"},
    {"variant_id": "f8d00000-0000-4000-8000-0000000000aa", "quantity": 1, "price": 1}]'::jsonb);
select t_assert((select items_total from orders where id = (select id from made)) = 34000,
  'items total is 2 x 10000 + 14000 from item_variants, whatever the client sent');
select t_assert((select delivery_fee_total from orders where id = (select id from made)) = 2500,
  'one vendor pays the base fee');
select t_assert((select total_payable from orders where id = (select id from made)) = 36500,
  'total is items plus fee, computed on the server');
select t_assert((select payment_method from orders where id = (select id from made)) = 'cash', 'cash only');
select t_assert((select address_line from orders where id = (select id from made)) = 'A street',
  'the address is snapshotted');
select t_assert((select count(*) from order_parts where order_id = (select id from made)) = 1, 'one part per vendor');
select t_assert((select status_code from order_parts where order_id = (select id from made)) = 'placed', 'part starts placed');
select t_assert((select flow_code from order_parts where order_id = (select id from made)) = 'delivery_platform', 'platform flow');
select t_assert((select commission_pct from order_parts where order_id = (select id from made)) = 25,
  'commission is snapshotted from the setting');
select t_assert((select prep_time_min from order_parts where order_id = (select id from made)) = 20, 'prep time snapshot');
select t_assert((select cancellable_until > now() from order_parts where order_id = (select id from made)), 'cancel window is set');
select t_assert((select sum(line_total) from order_items where part_id in (select id from order_parts where order_id = (select id from made))) = 34000,
  'lines are priced from the catalog');
select t_assert((select note from order_items where unit_price = 10000 and part_id in (select id from order_parts where order_id = (select id from made))) = 'no onions',
  'the note is kept');
select t_assert((select count(*) from order_events where order_id = (select id from made) and status_code = 'placed' and actor_role = 'system') = 1,
  'the first order event is written');
select t_assert((select derived_status from orders where id = (select id from made)) = 'placed', 'derived status is placed');
select t_assert(not (select needs_confirmation_call from orders where id = (select id from made)), 'a normal customer is not held');

-- two vendors: fee is base + 25% step, parts carry their position fee
truncate made;
insert into made select place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "f8d00000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);
select t_assert((select delivery_fee_total from orders where id = (select id from made)) = 3125,
  'two vendors: 2500 + 25% of 2500');
select t_assert((select sum(delivery_fee_step) from order_parts where order_id = (select id from made)) = 3125,
  'position fees add up to the fee');
select t_assert((select total_payable from orders where id = (select id from made)) = 21125, 'two-vendor total');

-- guards
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'ok', 'baseline call works');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-00000000000d', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:address_not_found', 'a deleted address is refused');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000002', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:address_not_found', 'someone else''s address is refused');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[]')$q$) = 'place_order:invalid_lines', 'empty cart');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '{"a": 1}')$q$) = 'place_order:invalid_lines', 'lines must be an array');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 0}]')$q$) = 'place_order:invalid_lines', 'quantity zero');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": -3}]')$q$) = 'place_order:invalid_lines', 'negative quantity');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 101}]')$q$) = 'place_order:invalid_lines', 'quantity cap');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "not-a-uuid", "quantity": 1}]')$q$) = 'place_order:invalid_lines', 'bad id');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-0000000000ff", "quantity": 1}]')$q$) = 'place_order:item_not_found', 'unknown variant');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000f", "quantity": 1}]')$q$) = 'place_order:item_unavailable', 'sold out item');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-000000000011", "quantity": 1}]')$q$) = 'place_order:item_unavailable', 'sold out variant');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000d", "quantity": 1}]')$q$) = 'place_order:vendor_unavailable', 'draft vendor');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-000000000012", "quantity": 1}]')$q$) = 'place_order:vendor_closed', 'a closed vendor cannot be ordered from');

-- The card and the order must agree. Whatever catalog_vendor_cards() says
-- about a vendor being open is exactly what place_order enforces: the vendor
-- the card shows as open can be ordered from, the one it shows as closed is
-- refused. Both read vendor_is_open (0034), and this assertion is what stops
-- the two from drifting apart when either side is edited later.
do $agree$
declare
  v_vendor uuid;
  v_variant uuid;
  v_open boolean;
  v_err text;
begin
  foreach v_vendor in array array[
      'f8b00000-0000-4000-8000-00000000000a'::uuid,  -- open all day
      'f8b00000-0000-4000-8000-000000000011'::uuid]  -- opens in two hours
  loop
    select is_open into v_open from catalog_vendor_cards(v_vendor);
    select iv.id into v_variant
      from item_variants iv join items i on i.id = iv.item_id
     where i.vendor_id = v_vendor order by iv.id limit 1;
    v_err := t_po(format($q$select place_order('f8a00000-0000-4000-8000-000000000001',
      '[{"variant_id": "%s", "quantity": 1}]')$q$, v_variant));
    perform t_assert(
      v_open = (v_err is distinct from 'place_order:vendor_closed'),
      format('card says open=%s and place_order answered %s for %s',
             v_open, coalesce(v_err, 'no error'), v_vendor));
    perform t_assert(v_open or v_err = 'place_order:vendor_closed',
      'the closed vendor is refused with the closed code');
  end loop;
end $agree$;
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-000000000010", "quantity": 1}]')$q$) = 'place_order:weight_item_not_supported', 'weight item');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}, {"variant_id": "f8d00000-0000-4000-8000-00000000000e", "quantity": 1}]')$q$) = 'place_order:mixed_delivery_modes', 'platform plus own rider is blocked');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}, {"variant_id": "f8d00000-0000-4000-8000-00000000000b", "quantity": 1}, {"variant_id": "f8d00000-0000-4000-8000-00000000000c", "quantity": 1}]')$q$) = 'place_order:too_many_vendors', 'three vendors with a max of two');

-- the same variant twice is one line; a note on only one of them survives
truncate made;
insert into made select place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000b", "quantity": 1},
    {"variant_id": "f8d00000-0000-4000-8000-00000000000b", "quantity": 2, "note": "extra sauce"}]');
select t_assert((select count(*) from order_items where part_id in (select id from order_parts where order_id = (select id from made))) = 1,
  'duplicate lines merge into one');
select t_assert((select quantity from order_items where part_id in (select id from order_parts where order_id = (select id from made))) = 3, 'quantities add up');
select t_assert((select note from order_items where part_id in (select id from order_parts where order_id = (select id from made))) = 'extra sauce',
  'the note on one duplicate is kept');
select t_assert((select items_total from orders where id = (select id from made))
  = (select sum(line_total) from order_items where part_id in (select id from order_parts where order_id = (select id from made))),
  'order total equals the sum of the item lines');
select t_assert(t_po(format($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1, "note": "%s"}]')$q$, repeat('x', 501))) = 'place_order:note_too_long', 'a 501 character note is refused');
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 60}, {"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 60}]')$q$) = 'place_order:invalid_lines', 'merged quantity over the cap is refused');

-- an own-rider cart on its own is fine and uses the own-rider flow
truncate made;
insert into made select place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000e", "quantity": 1}]');
select t_assert((select flow_code from order_parts where order_id = (select id from made)) = 'delivery_own_rider', 'own-rider flow');
select t_assert((select commission_pct from order_parts where order_id = (select id from made)) is null, 'no commission snapshot on an own-rider part');

-- people who cannot order
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000002"}', false);
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000002', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:profile_incomplete', 'incomplete profile');
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000006"}', false);
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000002', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:profile_incomplete', 'a guest has no profile and cannot order');
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000003"}', false);
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000003', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:blocked', 'blocked user');
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000004"}', false);
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000004', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:outstanding_debt', 'debt blocks the next order');
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]')$q$) = 'place_order:not_signed_in', 'no session');

-- a flagged customer's order is held for a confirmation call (Q27)
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000005"}', false);
truncate made;
insert into made select place_order('f8a00000-0000-4000-8000-000000000005',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]');
select t_assert((select needs_confirmation_call from orders where id = (select id from made)), 'flagged customer needs the call');
select t_assert((select is_held from order_parts where order_id = (select id from made)), 'and the part is held');

-- promo: the server prices it; a bad code rolls the whole order back
select set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000001"}', false);
truncate made;
insert into made select place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 2}, {"variant_id": "f8d00000-0000-4000-8000-0000000000aa", "quantity": 1}]', ' po10 ');
select t_assert((select discount_total from orders where id = (select id from made)) = 3400, '10% promo is 3400 of 34000');
select t_assert((select total_payable from orders where id = (select id from made)) = 33100, 'total after the promo is 34000 + 2500 - 3400');
select t_assert((select count(*) from promo_uses where order_id = (select id from made)) = 1, 'the redemption is recorded');
create temp table before_count as select count(*) as n from orders where customer_id = 'f8000000-0000-4000-8000-000000000001';
grant all on before_count to authenticated;
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]', 'NOSUCH')$q$) like 'place_order:promo_%', 'an unknown code is refused with a promo code');
select t_assert((select count(*) from orders where customer_id = 'f8000000-0000-4000-8000-000000000001') = (select n from before_count), 'and no order was left behind');

-- the order-level note (0232): one request for the whole order, guarded at
-- 500 characters, validated before the first write, stored on the order, and a
-- retry answers the order it already placed instead of applying the note twice.
-- Each call's id is kept under the key it was placed with, so every assertion
-- below names one order rather than whichever row a temp table happens to hold.
create temp table note_ids (key text primary key, id uuid);
grant all on note_ids to authenticated;
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]', null, 'delivery', 'note-key-1', repeat('x', 501))$q$) = 'place_order:note_too_long', 'a note over 500 characters is refused');
-- order_requests is not readable through RLS, so the proof that the refusal
-- wrote nothing is the absence of the order and the note, not a row count
select t_assert((select count(*) from orders where customer_id = 'f8000000-0000-4000-8000-000000000001' and note is not null) = 0, 'the refusal left no order and no note behind');

insert into note_ids select 'note-key-2', place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]', null, 'delivery', 'note-key-2', '  Ring the bell  ');
select t_assert((select note from orders where id = (select id from note_ids where key = 'note-key-2')) = 'Ring the bell', 'the note is stored on the order, trimmed');
select t_assert((select count(*) from order_items where part_id in (select id from order_parts where order_id = (select id from note_ids where key = 'note-key-2')) and note is not null) = 0, 'and it is not copied onto a line');

-- the same key again: the order it already placed, whatever the second call asked for
insert into note_ids select 'note-key-2-retry', place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 3}]', null, 'delivery', 'note-key-2', 'a different request');
select t_assert((select id from note_ids where key = 'note-key-2-retry') = (select id from note_ids where key = 'note-key-2'), 'a retry answers the order it already placed');
select t_assert((select count(*) from orders where customer_id = 'f8000000-0000-4000-8000-000000000001' and note = 'a different request') = 0, 'and the retry wrote no second order');
select t_assert((select note from orders where id = (select id from note_ids where key = 'note-key-2')) = 'Ring the bell', 'the retry did not rewrite the note');
-- the note check sits ahead of the retry on purpose, so a refused note leaves
-- no order_requests row pointing at an order that was never written
select t_assert(t_po($q$select place_order('f8a00000-0000-4000-8000-000000000001', '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]', null, 'delivery', 'note-key-2', repeat('y', 501))$q$) = 'place_order:note_too_long', 'a retry carrying an over-long note is refused rather than answered');
-- a line note still works beside the order note
insert into note_ids select 'note-key-3', place_order('f8a00000-0000-4000-8000-000000000001',
  '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1, "note": "no onions"}]', null, 'delivery', 'note-key-3', 'leave at the door');
select t_assert((select note from orders where id = (select id from note_ids where key = 'note-key-3')) = 'leave at the door', 'the order note and the line note live side by side');
select t_assert((select note from order_items where part_id in (select id from order_parts where order_id = (select id from note_ids where key = 'note-key-3'))) = 'no onions', 'the line keeps its own note');

-- the engines stay out of reach of clients
select t_assert(not has_function_privilege('authenticated', 'place_order_lines(jsonb)', 'execute'), 'the line resolver is internal');
select t_assert(not has_function_privilege('anon', 'place_order(uuid, jsonb, text, text, text, text)', 'execute'), 'anon cannot place orders');
select t_assert(has_function_privilege('authenticated', 'place_order(uuid, jsonb, text, text, text, text)', 'execute'), 'signed-in users can');
reset role;

-- Per-distance mode reads real distances. Only runs where PostGIS exists (CI);
-- the local no-PostGIS run skips it, so this path is verified in CI only.
do $po$
declare
  v_id uuid;
  v_expect bigint;
  v_km numeric;
begin
  if not exists (select 1 from pg_extension where extname = 'postgis') then
    raise notice 'per-distance place_order test skipped (no PostGIS)';
    return;
  end if;
  update settings set value = '"per_distance"' where key = 'delivery_fee_mode';
  update settings set value = '500' where key = 'per_km_rate';
  update vendor_branches set location = ST_GeogFromText('SRID=4326;POINT(34.9 31.2)')
   where vendor_id = 'f8b00000-0000-4000-8000-00000000000a';
  perform set_config('request.jwt.claims', '{"sub":"f8000000-0000-4000-8000-000000000001"}', true);
  v_id := place_order('f8a00000-0000-4000-8000-000000000001',
    '[{"variant_id": "f8d00000-0000-4000-8000-00000000000a", "quantity": 1}]');
  select st_distance(b.location, a.location) / 1000.0 into v_km
    from vendor_branches b, addresses a
   where b.vendor_id = 'f8b00000-0000-4000-8000-00000000000a'
     and a.id = 'f8a00000-0000-4000-8000-000000000001';
  v_expect := (calc_delivery_fee(jsonb_build_array(
      jsonb_build_object('distance_km', v_km, 'gap_km', null))) ->> 'fee_piasters')::bigint;
  perform t_assert((select delivery_fee_total from orders where id = v_id) = v_expect,
    'per-distance fee uses the branch-to-address distance');
  perform t_assert(v_expect > 2500, 'the distance actually raised the fee above the base');
end $po$;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '"flat"'::jsonb where key = 'delivery_fee_mode';
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
