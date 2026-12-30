-- 0380: the rider's line carries the amount a weighed line was bought at.
--
-- A supermarket sells by the kilo (0369 to 0378): the customer picks an amount
-- and `order_items.ordered_grams` records what was bought. The Dart test proves
-- the card draws it; only this proves the server sends it. Without it the app's
-- new line would be a client reading a field nobody writes, and the failure
-- would look like a missing amount on a real bag.
--
-- Runs as the authenticated role and rolls back. Rows are inserted directly
-- with ids no other test uses.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f3b00000-0000-4000-8000-000000000001'),
  ('f3b00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('f3b00000-0000-4000-8000-000000000001', 'google', true, 'Weigh Customer', '01000000301'),
  ('f3b00000-0000-4000-8000-000000000002', 'google', true, 'Weigh Rider', '01000000302');
insert into user_roles (user_id, role, status) values
  ('f3b00000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f3b10000-0000-4000-8000-00000000000a', 'supermarket', 'weigh-a',
   '{"ar": "سوبر ماركت", "en": "Market"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('f3b20000-0000-4000-8000-00000000000a', 'f3b10000-0000-4000-8000-00000000000a',
   'main', 20);

insert into orders (id, customer_id, address_line, address_phone,
                    needs_confirmation_call) values
  ('f3b30000-0000-4000-8000-000000000001', 'f3b00000-0000-4000-8000-000000000001',
   'El Salam St', '01099999931', false);
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment,
                         delivery_mode, flow_code, status_code, items_total,
                         prep_time_min, rider_id) values
  ('f3b40000-0000-4000-8000-000000000001', 'f3b30000-0000-4000-8000-000000000001',
   'f3b10000-0000-4000-8000-00000000000a', 'f3b20000-0000-4000-8000-00000000000a',
   'delivery', 'platform_riders', 'delivery_platform', 'ready', 9000, 20,
   'f3b00000-0000-4000-8000-000000000002');
insert into order_events (order_id, part_id, status_code, actor_role)
  values ('f3b30000-0000-4000-8000-000000000001', 'f3b40000-0000-4000-8000-000000000001',
          'placed', 'system');

-- created_at is set explicitly: the card orders its lines by (created_at, id),
-- and rows inserted in one statement share now(), so the weighed line would not
-- be the first one run to run.
insert into order_items (part_id, item_name, quantity, unit_price, line_total,
                         ordered_grams, created_at) values
  ('f3b40000-0000-4000-8000-000000000001', '{"ar": "أرز", "en": "Egyptian rice"}',
   1, 4500, 4500, 500, now() - interval '2 minutes'),
  ('f3b40000-0000-4000-8000-000000000001', '{"ar": "كفتة", "en": "Kofta"}',
   2, 2250, 4500, null, now() - interval '1 minute');

set role authenticated;
select set_config('request.jwt.claims',
                  '{"sub":"f3b00000-0000-4000-8000-000000000002"}', false);

create temp table weigh_card as
  select rider_card_json('f3b40000-0000-4000-8000-000000000001') as j;
grant select on weigh_card to authenticated;

select t_assert((select j -> 'lines' -> 0 ->> 'ordered_grams' from weigh_card) = '500',
  'the rider card carries the amount a weighed line was bought at (0380)');
select t_assert((select j -> 'lines' -> 0 ->> 'name_en' from weigh_card) = 'Egyptian rice',
  'the amount rides on the line that carries it, not merely somewhere on the card');
select t_assert((select j -> 'lines' -> 1 ->> 'name_en' from weigh_card) = 'Kofta',
  'the piece line is the one after the weighed line');
select t_assert((select j -> 'lines' -> 1 -> 'ordered_grams' from weigh_card) = 'null'::jsonb,
  'a line sold by the piece sends null, so the card draws no amount');
select t_assert((select j -> 'lines' -> 0 ->> 'quantity' from weigh_card) = '1',
  'the quantity is still the line it was, beside the amount');
