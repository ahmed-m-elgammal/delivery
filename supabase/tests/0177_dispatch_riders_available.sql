-- 0177: the dispatch board's riders figure.
-- Holds down: admin_dispatch_gaps answers riders_available as a number now, and
-- it counts what the tile says it counts: platform riders with is_online set,
-- right now. An offline rider, a vendor-linked rider and a plain customer are
-- not in it. Runs as the authenticated role, rolls back. Ids use the fc3 prefix.
reset role;
begin;

insert into auth.users (id)
  select ('fc300000-0000-4000-8000-00000000000' || i)::uuid from generate_series(1, 5) i;
insert into users (id, auth_provider, profile_complete, display_name, phone)
  select ('fc300000-0000-4000-8000-00000000000' || i)::uuid, 'google', true,
         'Dispatch Rider ' || i, '0100000020' || i
    from generate_series(1, 5) i;
insert into user_roles (user_id, role, status) values
  ('fc300000-0000-4000-8000-000000000001', 'rider', 'approved'),
  ('fc300000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc300000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fc300000-0000-4000-8000-000000000004', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc301000-0000-4000-8000-00000000000a', 'restaurant', 'disp-v',
   '{"ar": "مطعم", "en": "Dispatch Vendor"}', 'active');
-- 1 online platform rider, 2 offline platform rider, 3 online vendor rider
insert into riders (user_id, is_online, vendor_id) values
  ('fc300000-0000-4000-8000-000000000001', true, null),
  ('fc300000-0000-4000-8000-000000000002', false, null),
  ('fc300000-0000-4000-8000-000000000003', true, 'fc301000-0000-4000-8000-00000000000a');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc300000-0000-4000-8000-000000000004"}', false);
create temp table gaps as select admin_dispatch_gaps('7d') as j;
select t_assert((select (j ->> 'riders_available')::int from gaps) = 1,
  'riders_available counts the one online platform rider');
select t_assert((select j -> 'riders_available' from gaps) <> 'null'::jsonb,
  'and it is a figure, not the dash 0069 left');

-- the count follows the flag the rider sets, with no shift history involved
reset role;
update riders set is_online = true where user_id = 'fc300000-0000-4000-8000-000000000002';
set role authenticated;
create temp table gaps_two as select admin_dispatch_gaps('7d') as j;
select t_assert((select (j ->> 'riders_available')::int from gaps_two) = 2,
  'a second rider going online moves the figure');
reset role;
update riders set is_online = false where user_id = 'fc300000-0000-4000-8000-000000000001';
set role authenticated;
create temp table gaps_one as select admin_dispatch_gaps('7d') as j;
select t_assert((select (j ->> 'riders_available')::int from gaps_one) = 1,
  'and a rider going offline takes it back down');

-- a plain customer cannot read the board at all
select set_config('request.jwt.claims', '{"sub":"fc300000-0000-4000-8000-000000000005"}', false);
select t_assert(t_ms($q$select admin_dispatch_gaps('7d')$q$) like 'admin:%',
  'a plain customer is refused the board, so the figure is admin only');

rollback;
