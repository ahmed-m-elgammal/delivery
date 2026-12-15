-- 0177: the dispatch board's riders figure, and the body it is built from.
-- Holds down: admin_dispatch_gaps answers riders_available as a number now, and
-- it counts what the tile says it counts: platform riders with is_online set,
-- right now. An offline rider, a vendor-linked rider and a plain customer are
-- not in it. And the rest of the answer is still 0135's, which is what a copy
-- of an older body would quietly take away: unassigned_total is there, a
-- no-prep part the system accepted at placement is in the waiting list, and its
-- wait is measured from the accepted event and not from a ready event it never
-- had. Runs as the authenticated role, rolls back. Ids use the fc4 prefix: fc3 is 117_item_options.sql, and the suite runs one session.
reset role;
begin;

insert into auth.users (id)
  select ('fc400000-0000-4000-8000-00000000000' || i)::uuid from generate_series(1, 5) i;
insert into users (id, auth_provider, profile_complete, display_name, phone)
  select ('fc400000-0000-4000-8000-00000000000' || i)::uuid, 'google', true,
         case i when 4 then 'Dispatch Admin' else 'Dispatch Rider ' || i end,
         '0100000020' || i
    from generate_series(1, 5) i;
insert into user_roles (user_id, role, status) values
  ('fc400000-0000-4000-8000-000000000001', 'rider', 'approved'),
  ('fc400000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc400000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fc400000-0000-4000-8000-000000000004', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc401000-0000-4000-8000-00000000000a', 'restaurant', 'disp-v',
   '{"ar": "مطعم", "en": "Dispatch Vendor"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc302000-0000-4000-8000-00000000000a', 'fc401000-0000-4000-8000-00000000000a',
   'Main', 'Main St', array['0222222222'], ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
-- the figure as this test finds it: the suite runs every file in one session,
-- so other files' online riders are already counted. What this test means is
-- the change its own riders make, so it asserts the delta, not the total.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc400000-0000-4000-8000-000000000004"}', false);
create temp table gaps_before as
  select (admin_dispatch_gaps('7d') ->> 'riders_available')::int as n;
reset role;

-- 1 online platform rider, 2 offline platform rider, 3 online vendor rider
insert into riders (user_id, is_online, vendor_id) values
  ('fc400000-0000-4000-8000-000000000001', true, null),
  ('fc400000-0000-4000-8000-000000000002', false, null),
  ('fc400000-0000-4000-8000-000000000003', true, 'fc401000-0000-4000-8000-00000000000a');

insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call) values
  ('fc303000-0000-4000-8000-000000000001', 'fc400000-0000-4000-8000-000000000005',
   '12 Nile St', '01000000205', 5000, 2500, 0, 7500, false),
  ('fc303000-0000-4000-8000-000000000002', 'fc400000-0000-4000-8000-000000000005',
   '12 Nile St', '01000000205', 5000, 2500, 0, 7500, false);
-- one ready part, and one the system accepted at placement because nothing in
-- it needs preparing (0119): both are waiting for a rider, and only the second
-- one is the case 0124 and 0135 taught this function about
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct,
                         needs_preparation) values
  ('fc304000-0000-4000-8000-000000000001', 'fc303000-0000-4000-8000-000000000001',
   'fc401000-0000-4000-8000-00000000000a', 'fc302000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 5000, 0, 0, null,
   now() - interval '6 minutes', 20, true),
  ('fc304000-0000-4000-8000-000000000002', 'fc303000-0000-4000-8000-000000000002',
   'fc401000-0000-4000-8000-00000000000a', 'fc302000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'delivery', 'accepted', 5000, 0, 0, null,
   null, 20, false);
insert into order_events (order_id, part_id, status_code, actor_role, at) values
  ('fc303000-0000-4000-8000-000000000001', 'fc304000-0000-4000-8000-000000000001',
   'ready', 'vendor_staff', now() - interval '6 minutes'),
  ('fc303000-0000-4000-8000-000000000002', 'fc304000-0000-4000-8000-000000000002',
   'accepted', 'vendor_staff', now() - interval '3 minutes');

create or replace function pg_temp.mine_0177(p_j jsonb) returns jsonb language sql as $$
  select coalesce((select jsonb_agg(e order by ord)
                     from jsonb_array_elements(p_j -> 'unassigned') with ordinality t(e, ord)
                    where e ->> 'part_id' like 'fc304000-0000-4000-8000-0000000000%'), '[]'::jsonb)
$$;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc400000-0000-4000-8000-000000000004"}', false);
create temp table gaps as select admin_dispatch_gaps('7d') as j;
select t_assert((select (j ->> 'riders_available')::int from gaps)
                 = (select n from gaps_before) + 1,
  'riders_available counts the one online platform rider');
select t_assert((select j -> 'riders_available' from gaps) <> 'null'::jsonb,
  'and it is a figure, not the dash 0069 left');
select t_assert((select j ? 'unassigned_total' from gaps),
  'unassigned_total is still in the answer (0135), which the board reads for "200 of 340"');
select t_assert((select (j ->> 'unassigned_total')::int from gaps) >= 2,
  'and it counts the waiting parts, not nothing');
select t_assert((select jsonb_array_length(pg_temp.mine_0177(j)) from gaps) = 2,
  'both of this file''s waiting parts are listed: the ready one and the no-prep one the system accepted');
select t_assert((select (e ->> 'age_min')::numeric from gaps, jsonb_array_elements(pg_temp.mine_0177(j)) e
                  where e ->> 'part_id' = 'fc304000-0000-4000-8000-000000000002') between 2.5 and 3.5,
  'a no-prep accepted part waits from its accepted event, so it has a wait and not a null');
select t_assert((select (e ->> 'age_min')::numeric from gaps, jsonb_array_elements(pg_temp.mine_0177(j)) e
                  where e ->> 'part_id' = 'fc304000-0000-4000-8000-000000000001') between 5.5 and 6.5,
  'and a ready part still waits from its ready event');

-- the count follows the flag the rider sets, with no shift history involved
reset role;
update riders set is_online = true where user_id = 'fc400000-0000-4000-8000-000000000002';
set role authenticated;
create temp table gaps_two as select admin_dispatch_gaps('7d') as j;
select t_assert((select (j ->> 'riders_available')::int from gaps_two)
                 = (select n from gaps_before) + 2,
  'a second rider going online moves the figure');
reset role;
update riders set is_online = false where user_id = 'fc400000-0000-4000-8000-000000000001';
set role authenticated;
create temp table gaps_one as select admin_dispatch_gaps('7d') as j;
select t_assert((select (j ->> 'riders_available')::int from gaps_one)
                 = (select n from gaps_before) + 1,
  'and a rider going offline takes it back down');

-- a plain customer cannot read the board at all
select set_config('request.jwt.claims', '{"sub":"fc400000-0000-4000-8000-000000000005"}', false);
select t_assert(t_ms($q$select admin_dispatch_gaps('7d')$q$) = 'admin_orders:not_admin',
  'a plain customer is refused the board, so the figure is admin only');

rollback;
