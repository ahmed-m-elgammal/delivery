-- 0198: an admin releases a held order, and the order becomes the one that
-- would have been placed had the customer not been flagged.
--
-- The hold is 0025's: needs_confirmation_call on the order sets is_held on every
-- part, which hides them from the vendor board and the vendor's own reads.
-- Nothing wrote call_confirmed_at before this, so a held order could only be
-- cancelled.
--
-- Self-contained: ids use the fe20 prefix, and it rolls back.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe200000-0000-4000-8000-000000000001'),
  ('fe200000-0000-4000-8000-000000000002'),
  ('fe200000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fe200000-0000-4000-8000-000000000001', 'google', true, 'Admin 198'),
  ('fe200000-0000-4000-8000-000000000002', 'google', true, 'Customer 198'),
  ('fe200000-0000-4000-8000-000000000003', 'google', true, 'Staff 198');
insert into user_roles (user_id, role, status) values
  ('fe200000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fe200000-0000-4000-8000-000000000003', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe201000-0000-4000-8000-00000000000a', 'restaurant', 'ac198-a', '{"en": "A"}', 'active', 'platform_riders');
insert into vendor_staff (vendor_id, user_id) values
  ('fe201000-0000-4000-8000-00000000000a', 'fe200000-0000-4000-8000-000000000003');

-- one dish the shop makes, one bottle it does not
insert into items (id, vendor_id, name, needs_preparation) values
  ('fe202000-0000-4000-8000-00000000000a', 'fe201000-0000-4000-8000-00000000000a', '{"en": "Koshary"}', true),
  ('fe202000-0000-4000-8000-00000000000b', 'fe201000-0000-4000-8000-00000000000a', '{"en": "Water"}', false);

-- a flagged customer's order: held at placement (Q27)
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fe203000-0000-4000-8000-000000000001', 'fe200000-0000-4000-8000-000000000002', 'St', '01099999992', true);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fe204000-0000-4000-8000-000000000001', 'fe203000-0000-4000-8000-000000000001',
   'fe201000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 6000, 20, 20, true);
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe204000-0000-4000-8000-000000000001', 'fe202000-0000-4000-8000-00000000000a', '{"en": "Koshary"}', 1, 4000, 4000),
  ('fe204000-0000-4000-8000-000000000001', 'fe202000-0000-4000-8000-00000000000b', '{"en": "Water"}', 1, 2000, 2000);

select t_assert((select is_held from order_parts where id = 'fe204000-0000-4000-8000-000000000001'),
  'the part is held before the release');

-- a customer cannot release their own hold
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe200000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms($q$select admin_confirm_order('fe203000-0000-4000-8000-000000000001')$q$) = 'admin_orders:not_admin',
  'a customer cannot release a hold');
select set_config('request.jwt.claims', '{"sub":"fe200000-0000-4000-8000-000000000001"}', false);
select admin_confirm_order('fe203000-0000-4000-8000-000000000001', 'called, confirmed');
select t_assert(t_ms($q$select admin_confirm_order('fe203000-0000-4000-8000-000000000001')$q$) = 'admin_orders:already_confirmed',
  'releasing twice is refused, not silently repeated');
reset role;

select t_assert((select call_confirmed_at from orders where id = 'fe203000-0000-4000-8000-000000000001') is not null,
  'the hold is released');
select t_assert((select call_confirmed_by from orders where id = 'fe203000-0000-4000-8000-000000000001') = 'fe200000-0000-4000-8000-000000000001',
  'and it says who released it');
-- 0202: the flag comes down with the release, so no reader that asks it alone
-- still sees a held order - the card's pill, its release action and its
-- "already closed" wording all read needsConfirmationCall
select t_assert(not (select needs_confirmation_call from orders where id = 'fe203000-0000-4000-8000-000000000001'),
  'the released order is no longer waiting on a call');
select t_assert(not (admin_order_json('fe203000-0000-4000-8000-000000000001') ->> 'needsConfirmationCall')::boolean,
  'and the card reads it that way: no pill, no release action');
select t_assert(not (select is_held from order_parts where id = 'fe204000-0000-4000-8000-000000000001'),
  'the 0025 trigger un-held the part, so the vendor can see it again');

-- the dish still needs the shop to accept it; nothing is accepted on its behalf
select t_assert(not exists (select 1 from order_events
                             where part_id = 'fe204000-0000-4000-8000-000000000001'
                               and status_code = 'accepted'),
  'a part with something to prepare is not accepted for the shop');

select t_assert(exists (select 1 from audit_log
                         where action = 'admin_confirm_order'
                           and row_id = 'fe203000-0000-4000-8000-000000000001'
                           and actor_id = 'fe200000-0000-4000-8000-000000000001'),
  'the release is on the audit log with the admin who did it');

-- a second order of nothing but bottles: the release writes the acceptance the
-- placement would have written, with role system
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fe203000-0000-4000-8000-000000000002', 'fe200000-0000-4000-8000-000000000002', 'St', '01099999992', true);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fe204000-0000-4000-8000-000000000002', 'fe203000-0000-4000-8000-000000000002',
   'fe201000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 2000, 20, 20, false);
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe204000-0000-4000-8000-000000000002', 'fe202000-0000-4000-8000-00000000000b', '{"en": "Water"}', 1, 2000, 2000);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe200000-0000-4000-8000-000000000001"}', false);
select admin_confirm_order('fe203000-0000-4000-8000-000000000002');
reset role;

select t_assert((select status_code from order_parts where id = 'fe204000-0000-4000-8000-000000000002') = 'accepted',
  'a released order of nothing but bottles is accepted, as it would have been at placement');
select t_assert(exists (select 1 from order_events
                         where part_id = 'fe204000-0000-4000-8000-000000000002'
                           and status_code = 'accepted'
                           and actor_role = 'system'
                           and meta ->> 'source' = 'admin_confirm_order'
                           and meta ->> 'released_by' = 'fe200000-0000-4000-8000-000000000001'),
  'the acceptance is a system event that says it came from a release');
select t_assert((select derived_status from orders where id = 'fe203000-0000-4000-8000-000000000002') = 'accepted',
  'and the order reads accepted, not placed');

rollback;
