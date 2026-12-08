-- 0141: the vendor's own promos.
-- A vendor reads only its own promos (never another vendor's, never a platform
-- code), sees how many orders used each, and can only submit a draft for
-- approval or switch an active code off; it can never write 'active' itself.
-- Runs as the authenticated role. Rolls back. Ids no other test uses.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fbd00000-0000-4000-8000-000000000001'),
  ('fbd00000-0000-4000-8000-000000000002'),
  ('fbd00000-0000-4000-8000-000000000003'),
  ('fbd00000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fbd00000-0000-4000-8000-000000000001', 'google', true, 'Promo vendor A', '01000000041'),
  ('fbd00000-0000-4000-8000-000000000002', 'google', true, 'Promo vendor B', '01000000042'),
  ('fbd00000-0000-4000-8000-000000000003', 'google', true, 'Promo customer', '01000000043'),
  ('fbd00000-0000-4000-8000-000000000004', 'google', true, 'Marketak admin', '01000000044');
insert into vendors (id, type_code, slug, name, status) values
  ('fbd01000-0000-4000-8000-00000000000a', 'restaurant', 'promo-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fbd01000-0000-4000-8000-00000000000b', 'restaurant', 'promo-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fbd02000-0000-4000-8000-00000000000a', 'fbd01000-0000-4000-8000-00000000000a', 'main', 20),
  ('fbd02000-0000-4000-8000-00000000000b', 'fbd01000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fbd01000-0000-4000-8000-00000000000a', 'fbd00000-0000-4000-8000-000000000001', 'owner'),
  ('fbd01000-0000-4000-8000-00000000000b', 'fbd00000-0000-4000-8000-000000000002', 'owner');
insert into orders (id, customer_id, address_line, address_phone) values
  ('fbd03000-0000-4000-8000-000000000001', 'fbd00000-0000-4000-8000-000000000003', 'Promo St', '01099999981'),
  ('fbd03000-0000-4000-8000-000000000002', 'fbd00000-0000-4000-8000-000000000003', 'Promo St 2', null);

-- vendor A: a draft, a live code with two uses, an ended draft
-- vendor B: one live code. platform: one live code.
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, approved_by, funded_by) values
  ('fbd05000-0000-4000-8000-000000000001', 'VPA1', 'vendor',
   'fbd01000-0000-4000-8000-00000000000a', 'products', 'percent', 10,
   now() - interval '1 day', now() + interval '10 days', 'draft', null, 'vendor'),
  ('fbd05000-0000-4000-8000-000000000002', 'VPA2', 'vendor',
   'fbd01000-0000-4000-8000-00000000000a', 'both', 'free_delivery', null,
   now() - interval '5 days', now() + interval '20 days', 'active',
   'fbd00000-0000-4000-8000-000000000004', 'vendor'),
  ('fbd05000-0000-4000-8000-000000000003', 'VPA3', 'vendor',
   'fbd01000-0000-4000-8000-00000000000a', 'products', 'fixed', 2500,
   now() - interval '30 days', now() - interval '1 day', 'draft', null, 'vendor'),
  ('fbd05000-0000-4000-8000-000000000004', 'VPB1', 'vendor',
   'fbd01000-0000-4000-8000-00000000000b', 'products', 'percent', 15,
   now() - interval '1 day', now() + interval '10 days', 'active', null, 'vendor'),
  ('fbd05000-0000-4000-8000-000000000005', 'VPLAT1', 'platform', null,
   'products', 'percent', 5, now() - interval '1 day', now() + interval '10 days',
   'active', null, 'platform');
insert into promo_uses (promo_id, user_id, order_id, amount) values
  ('fbd05000-0000-4000-8000-000000000002', 'fbd00000-0000-4000-8000-000000000003',
   'fbd03000-0000-4000-8000-000000000001', 1000),
  ('fbd05000-0000-4000-8000-000000000002', 'fbd00000-0000-4000-8000-000000000003',
   'fbd03000-0000-4000-8000-000000000002', 1500);

create or replace function t_act_100(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_100(text) to authenticated;

-- the codes the list carries, sorted, so the assertion never depends on order
create or replace function t_codes_100(p_branch uuid) returns text[]
language sql stable as $f$
  select array_agg(x ->> 'code' order by x ->> 'code')
    from jsonb_array_elements(vendor_promos_list(p_branch)) x
$f$;
grant execute on function t_codes_100(uuid) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbd00000-0000-4000-8000-000000000001"}', false);

-- read: this vendor's three, and nothing else
select t_assert(t_codes_100('fbd02000-0000-4000-8000-00000000000a') = array['VPA1', 'VPA2', 'VPA3'],
  'the list carries the vendor''s three promos');
select t_assert(not ('VPB1' = any (t_codes_100('fbd02000-0000-4000-8000-00000000000a'))),
  'another vendor''s promo is not in the list');
select t_assert(not ('VPLAT1' = any (t_codes_100('fbd02000-0000-4000-8000-00000000000a'))),
  'a platform promo is not in the vendor''s list');
select t_assert(((select x ->> 'redemptions' from jsonb_array_elements(
    vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')) x
    where x ->> 'code' = 'VPA2'))::int = 2, 'the live code counts its two uses');
select t_assert(((select x ->> 'status' from jsonb_array_elements(
    vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')) x
    where x ->> 'code' = 'VPA1')) = 'draft', 'a draft reads as a draft');
select t_assert(((select x ->> 'approved_by_name' from jsonb_array_elements(
    vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')) x
    where x ->> 'code' = 'VPA2')) = 'Marketak admin', 'the approved code names who approved it');
select t_assert(((select x ->> 'approved_by_name' from jsonb_array_elements(
    vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')) x
    where x ->> 'code' = 'VPA1')) is null, 'a draft names nobody');
select t_assert(((select x ->> 'expires_at' from jsonb_array_elements(
    vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')) x
    where x ->> 'code' = 'VPA3')) = ((now() - interval '1 day')
    at time zone 'Africa/Cairo')::date::text, 'the day is the Cairo calendar day');
select t_assert(((select x ->> 'value' from jsonb_array_elements(
    vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')) x
    where x ->> 'code' = 'VPA1'))::numeric = 10, 'a percent keeps its value');

-- switch on: a draft is submitted, never made live
select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000001', true);
reset role;
select t_assert((select status from promos where id = 'fbd05000-0000-4000-8000-000000000001')
  = 'pending', 'turning a draft on submits it for approval');
select t_assert((select approved_by from promos where id = 'fbd05000-0000-4000-8000-000000000001')
  is null, 'a submitted code is not approved by the vendor');
select t_assert(exists (select 1 from audit_log
  where action = 'vendor_set_promo_active'
    and row_id = 'fbd05000-0000-4000-8000-000000000001'
    and diff ->> 'to' = 'pending'), 'the switch leaves an audit row');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbd00000-0000-4000-8000-000000000001"}', false);
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000001', true)$q$)
  = 'vendor_promo:wrong_state', 'a code already waiting for approval cannot be submitted twice');

-- switch off: an active code goes back to draft and loses its approval
select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000002', false);
reset role;
select t_assert((select status from promos where id = 'fbd05000-0000-4000-8000-000000000002')
  = 'draft', 'turning a live code off puts it back to draft');
select t_assert((select approved_by from promos where id = 'fbd05000-0000-4000-8000-000000000002')
  is null, 'a switched-off code keeps no approval');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbd00000-0000-4000-8000-000000000001"}', false);
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000002', false)$q$)
  = 'vendor_promo:wrong_state', 'a draft cannot be switched off');

-- an ended code cannot be submitted, because nothing would honour it
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000003', true)$q$)
  = 'vendor_promo:promo_expired', 'an ended code cannot be submitted');
-- someone else's code, a platform code and an unknown id all answer alike
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000004', false)$q$)
  = 'vendor_promo:not_your_promo', 'another vendor''s code is refused');
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000005', false)$q$)
  = 'vendor_promo:not_your_promo', 'a platform code is not the vendor''s to switch');
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-0000000000ff', false)$q$)
  = 'vendor_promo:promo_not_found', 'an unknown code says not found');
select t_assert(t_act_100($q$select vendor_promos_list('fbd02000-0000-4000-8000-00000000000b')$q$)
  = 'vendor_promo:not_your_promo', 'another branch''s list is refused');

-- the other vendor sees its own one
select set_config('request.jwt.claims', '{"sub":"fbd00000-0000-4000-8000-000000000002"}', false);
select t_assert(t_codes_100('fbd02000-0000-4000-8000-00000000000b') = array['VPB1'],
  'the other vendor reads its own promo');
select t_assert(t_act_100($q$select vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_promo:not_your_promo', 'and not this vendor''s branch');

-- a customer is not vendor staff, and a signed-in session with no subject is
-- not signed in at all
select set_config('request.jwt.claims', '{"sub":"fbd00000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_100($q$select vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_promo:not_your_promo', 'a customer cannot read a vendor''s promos');
select t_assert(t_act_100($q$select vendor_set_promo_active('fbd05000-0000-4000-8000-000000000001', false)$q$)
  = 'vendor_promo:not_your_promo', 'a customer cannot switch one');
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_act_100($q$select vendor_promos_list('fbd02000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_promo:not_signed_in', 'no subject is not signed in');

-- grants
select t_assert(has_function_privilege('authenticated',
  'vendor_promos_list(uuid)', 'execute'), 'a signed-in session can read the list');
select t_assert(has_function_privilege('authenticated',
  'vendor_set_promo_active(uuid, boolean)', 'execute'), 'a signed-in session can switch one');
select t_assert(not has_function_privilege('anon',
  'vendor_promos_list(uuid)', 'execute'), 'anon cannot read a list');
select t_assert(not has_function_privilege('anon',
  'vendor_set_promo_active(uuid, boolean)', 'execute'), 'anon cannot switch one');
select t_assert(not has_function_privilege('authenticated',
  'vendor_promos_guard(uuid)', 'execute'), 'the guard stays uncallable');

reset role;
drop function t_codes_100(uuid);
drop function t_act_100(text);
rollback;
