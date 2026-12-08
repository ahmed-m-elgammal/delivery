-- 0131: the pool card knows a bag with nothing to prepare has no ready time.
--
-- 0121 put a no-prep part in the pool at placement, where ready_at is null by
-- design, and the card read "Ready time unknown" about it. The payload now says
-- whether anything still waiting has to be cooked, so the card can say what it
-- means. Self-contained: ids use the fd99 prefix, and the file rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd990000-0000-4000-8000-000000000001'),
  ('fd990000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fd990000-0000-4000-8000-000000000001', 'google', true, 'Customer 099'),
  ('fd990000-0000-4000-8000-000000000002', 'google', true, 'Rider 099');
insert into user_roles (user_id, role, status) values
  ('fd990000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd990000-0000-4000-8000-000000000002', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd99b000-0000-4000-8000-00000000000a', 'market', 'pc99-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('fd99b000-0000-4000-8000-00000000000b', 'market', 'pc99-b', '{"en": "B"}', 'active', 'platform_riders');

-- sealed: one bag, nothing to prepare, accepted at placement, no ready time
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fd993000-0000-4000-8000-000000000001', 'fd990000-0000-4000-8000-000000000001', 1000, 2500, 3500),
  ('fd993000-0000-4000-8000-000000000002', 'fd990000-0000-4000-8000-000000000001', 5000, 2500, 7500),
  ('fd993000-0000-4000-8000-000000000003', 'fd990000-0000-4000-8000-000000000001', 6000, 2500, 8500),
  ('fd993000-0000-4000-8000-000000000004', 'fd990000-0000-4000-8000-000000000001', 6000, 2500, 8500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fd994000-0000-4000-8000-000000000001', 'fd993000-0000-4000-8000-000000000001',
   'fd99b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd994000-0000-4000-8000-000000000002', 'fd993000-0000-4000-8000-000000000002',
   'fd99b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 5000, 20, 20, true),
  -- the mixed cart: the bottle waits now, the dish is still with the kitchen
  ('fd994000-0000-4000-8000-000000000003', 'fd993000-0000-4000-8000-000000000003',
   'fd99b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd994000-0000-4000-8000-000000000004', 'fd993000-0000-4000-8000-000000000003',
   'fd99b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true),
  -- and the same cart once both bags wait
  ('fd994000-0000-4000-8000-000000000005', 'fd993000-0000-4000-8000-000000000004',
   'fd99b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd994000-0000-4000-8000-000000000006', 'fd993000-0000-4000-8000-000000000004',
   'fd99b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true);

update order_parts set status_code = 'accepted', accepted_at = now() - interval '5 minutes'
 where id in ('fd994000-0000-4000-8000-000000000001', 'fd994000-0000-4000-8000-000000000003',
              'fd994000-0000-4000-8000-000000000005');
update order_parts set status_code = 'accepted', accepted_at = now() - interval '4 minutes'
 where id in ('fd994000-0000-4000-8000-000000000004');
update order_parts set status_code = 'accepted', accepted_at = now() - interval '6 minutes'
 where id = 'fd994000-0000-4000-8000-000000000002';
update order_parts set status_code = 'ready', ready_at = now() - interval '3 minutes'
 where id = 'fd994000-0000-4000-8000-000000000002';
update order_parts set status_code = 'ready', ready_at = now() - interval '2 minutes'
 where id = 'fd994000-0000-4000-8000-000000000006';

select set_config('request.jwt.claims', '{"sub":"fd990000-0000-4000-8000-000000000002"}', false);

-- a cart with nothing to prepare: no ready time, and the card can say why
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000001') ->> 'ready_at') is null,
  'a no-prep bag has no ready time, which is what the card used to read as unknown');
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000001') ->> 'needs_preparation')::boolean
                is false,
  'and the payload says nothing in it needs preparing');

-- a cooked bag keeps both the clock and the old answer
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000002') ->> 'needs_preparation')::boolean,
  'a bag that needed preparation still says so');
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000002') ->> 'ready_at') is not null,
  'and keeps its ready time');

-- the mixed cart while the dish is still cooking: only the bottle waits, so the
-- card is right to say there is nothing to prepare in what it is offering
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000003') ->> 'part_count')::int = 1,
  'only the bottle is waiting in the mixed cart');
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000003') ->> 'needs_preparation')::boolean
                is false,
  'so nothing in it needs preparing');
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000003') ->> 'ready_at') is null,
  'and there is no ready time to show');

-- once both bags wait, the answer flips: somebody does still have to cook
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000004') ->> 'part_count')::int = 2,
  'both bags wait in the same cart once the dish is ready');
select t_assert((rider_pool_card_json('fd993000-0000-4000-8000-000000000004') ->> 'needs_preparation')::boolean,
  'and the cart says a bag in it needed preparation');
rollback;
