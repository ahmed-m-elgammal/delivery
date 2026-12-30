-- 0381: the shop's card carries the amount a weighed line was bought at.
--
-- 0380 proves the rider's card sends it. This proves the other side that
-- handles the goods: the card the shop packs from is `vendor_card_json`,
-- reached through `vendor_board_card`, and its lines carried the name, the
-- quantity and the note with no amount.
--
-- Runs as the authenticated role and rolls back. Rows are inserted directly
-- with ids no other test uses.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f3c00000-0000-4000-8000-000000000001'),
  ('f3c00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('f3c00000-0000-4000-8000-000000000001', 'google', true, 'Weigh Shop Owner', '01000000401'),
  ('f3c00000-0000-4000-8000-000000000002', 'google', true, 'Weigh Shop Customer', '01000000402');
insert into vendors (id, type_code, slug, name, status) values
  ('f3c10000-0000-4000-8000-00000000000a', 'supermarket', 'weigh-shop',
   '{"ar": "سوبر ماركت", "en": "Market"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('f3c20000-0000-4000-8000-00000000000a', 'f3c10000-0000-4000-8000-00000000000a',
   'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('f3c10000-0000-4000-8000-00000000000a', 'f3c00000-0000-4000-8000-000000000001',
   'owner');

insert into orders (id, customer_id, address_line, address_phone,
                    needs_confirmation_call) values
  ('f3c30000-0000-4000-8000-000000000001', 'f3c00000-0000-4000-8000-000000000002',
   'El Salam St', '01099999941', false);
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment,
                         delivery_mode, flow_code, status_code, items_total,
                         prep_time_min, needs_preparation) values
  ('f3c40000-0000-4000-8000-000000000001', 'f3c30000-0000-4000-8000-000000000001',
   'f3c10000-0000-4000-8000-00000000000a', 'f3c20000-0000-4000-8000-00000000000a',
   'delivery', 'platform_riders', 'delivery_platform', 'accepted', 9000, 20, true);
insert into order_events (order_id, part_id, status_code, actor_role)
  values ('f3c30000-0000-4000-8000-000000000001', 'f3c40000-0000-4000-8000-000000000001',
          'accepted', 'vendor_staff');

-- created_at is set explicitly: the card orders its lines by (created_at, id),
-- and rows inserted in one statement share now(), so the weighed line would not
-- be the first one run to run.
insert into order_items (part_id, item_name, quantity, unit_price, line_total,
                         ordered_grams, created_at) values
  ('f3c40000-0000-4000-8000-000000000001', '{"ar": "أرز", "en": "Egyptian rice"}',
   1, 4500, 4500, 500, now() - interval '2 minutes'),
  ('f3c40000-0000-4000-8000-000000000001', '{"ar": "كفتة", "en": "Kofta"}',
   2, 2250, 4500, null, now() - interval '1 minute');

set role authenticated;
select set_config('request.jwt.claims',
                  '{"sub":"f3c00000-0000-4000-8000-000000000001"}', false);

create temp table weigh_shop_card as
  select vendor_board_card('f3c40000-0000-4000-8000-000000000001') as c;
grant select on weigh_shop_card to authenticated;

select t_assert((select c -> 'lines' -> 0 ->> 'ordered_grams' from weigh_shop_card) = '500',
  'the shop card carries the amount a weighed line was bought at (0381)');
select t_assert((select c -> 'lines' -> 0 ->> 'name_en' from weigh_shop_card) = 'Egyptian rice',
  'the amount rides on the line that carries it, not merely somewhere on the card');
select t_assert((select c -> 'lines' -> 1 -> 'ordered_grams' from weigh_shop_card) = 'null'::jsonb,
  'a line sold by the piece sends null, so the card draws no amount');

-- the shop next door gets no card at all, so the amount is not readable from it
select set_config('request.jwt.claims',
                  '{"sub":"f3c00000-0000-4000-8000-000000000002"}', false);
select t_assert(vendor_board_card('f3c40000-0000-4000-8000-000000000001') is null,
  'a customer reads no shop card, so the packer''s line is the shop''s alone');
