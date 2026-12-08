-- 0142: the admin deciding a vendor's promo submission.
-- The queue lists the vendor's codes only (never the platform's own), the ones
-- waiting first; approving records who approved it, rejecting records the
-- decision without naming an approver, and neither can touch a code that is not
-- waiting. Runs as the authenticated role. Rolls back. Ids use the fbe prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fbe00000-0000-4000-8000-000000000001'),
  ('fbe00000-0000-4000-8000-000000000002'),
  ('fbe00000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fbe00000-0000-4000-8000-000000000001', 'google', true, 'Queue admin', '01000000051'),
  ('fbe00000-0000-4000-8000-000000000002', 'google', true, 'Queue vendor', '01000000052'),
  ('fbe00000-0000-4000-8000-000000000003', 'google', true, 'Queue customer', '01000000053');
insert into user_roles (user_id, role, status) values
  ('fbe00000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fbe01000-0000-4000-8000-00000000000a', 'restaurant', 'queue-a',
   '{"ar": "مطعم الطابور", "en": "Queue Kitchen"}', 'active'),
  ('fbe01000-0000-4000-8000-00000000000b', 'restaurant', 'queue-b',
   '{"ar": "مطعم تاني", "en": "Another Kitchen"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fbe01000-0000-4000-8000-00000000000a', 'fbe00000-0000-4000-8000-000000000002', 'owner');

-- a submission waiting for a decision, a live code, a draft, a submission whose
-- last day passed while it waited, and one platform code that is not the queue's
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, approved_by, funded_by) values
  ('fbe05000-0000-4000-8000-000000000001', 'FBE1', 'vendor',
   'fbe01000-0000-4000-8000-00000000000a', 'products', 'percent', 10,
   now() - interval '1 day', now() + interval '10 days', 'pending', null, 'vendor'),
  ('fbe05000-0000-4000-8000-000000000002', 'FBE2', 'vendor',
   'fbe01000-0000-4000-8000-00000000000a', 'both', 'fixed', 1500,
   now() - interval '3 days', now() + interval '20 days', 'active',
   'fbe00000-0000-4000-8000-000000000001', 'vendor'),
  ('fbe05000-0000-4000-8000-000000000003', 'FBE3', 'vendor',
   'fbe01000-0000-4000-8000-00000000000a', 'products', 'percent', 5,
   now() - interval '30 days', now() - interval '1 day', 'pending', null, 'vendor'),
  ('fbe05000-0000-4000-8000-000000000004', 'FBE4', 'vendor',
   'fbe01000-0000-4000-8000-00000000000a', 'products', 'percent', 20,
   now() - interval '1 day', now() + interval '10 days', 'draft', null, 'vendor'),
  ('fbe05000-0000-4000-8000-000000000005', 'FBE9', 'platform', null,
   'products', 'percent', 5, now() - interval '1 day', now() + interval '10 days',
   'active', null, 'platform'),
  -- two submissions the approval must refuse: a vendor code is products-only
  -- until a vendor-funded delivery discount has somewhere to be booked
  ('fbe05000-0000-4000-8000-000000000006', 'FBE5', 'vendor',
   'fbe01000-0000-4000-8000-00000000000a', 'both', 'percent', 10,
   now() - interval '1 day', now() + interval '10 days', 'pending', null, 'vendor'),
  ('fbe05000-0000-4000-8000-000000000007', 'FBE6', 'vendor',
   'fbe01000-0000-4000-8000-00000000000a', 'delivery_fee', 'free_delivery', null,
   now() - interval '1 day', now() + interval '10 days', 'pending', null, 'vendor');

create or replace function t_act_142(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_142(text) to authenticated;

create or replace function t_codes_142() returns text[]
language sql stable as $f$
  select array_agg(x ->> 'code' order by x ->> 'code')
    from jsonb_array_elements(admin_vendor_promos()) x
$f$;
grant execute on function t_codes_142() to authenticated;

-- signed out, a customer and vendor staff are all refused
select t_assert(t_act_142($q$select admin_vendor_promos()$q$) = 'admin_promos:not_signed_in',
  'signed out is refused');
set role anon;
select t_assert(not has_function_privilege('anon', 'admin_vendor_promos()', 'execute'),
  'anon has no execute on the queue');
select t_assert(not has_function_privilege('anon', 'admin_approve_vendor_promo(uuid)', 'execute'),
  'anon cannot approve');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_142($q$select admin_vendor_promos()$q$) = 'admin_promos:not_admin',
  'a customer cannot read the queue');
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000001')$q$)
  = 'admin_promos:not_admin', 'the vendor who submitted it cannot approve it');
select t_assert(t_act_142($q$select admin_reject_vendor_promo('fbe05000-0000-4000-8000-000000000001')$q$)
  = 'admin_promos:not_admin', 'nor reject it');

-- the admin's session
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000001"}', false);
-- other test files leave their own vendor codes behind (006, 008, 017), so this
-- asserts ours are all in the queue rather than that the table holds nothing
-- else. The queue is meant to list every vendor's codes.
select t_assert(array['FBE1', 'FBE2', 'FBE3', 'FBE4'] <@ t_codes_142(),
  'the queue carries the vendor''s four codes');
select t_assert(not ('FBE9' = any (t_codes_142())), 'a platform code is not in the vendor queue');
select t_assert((select x ->> 'code'
    from jsonb_array_elements(admin_vendor_promos()) with ordinality as t(x, ord)
   where x ->> 'code' in ('FBE1', 'FBE2', 'FBE3', 'FBE4')
   order by ord limit 1) in ('FBE1', 'FBE3'),
  'a code waiting for a decision comes first');
select t_assert(((select x -> 'vendorName' ->> 'en' from jsonb_array_elements(admin_vendor_promos()) x
    where x ->> 'code' = 'FBE1')) = 'Queue Kitchen', 'the row names the vendor');
select t_assert(((select x ->> 'status' from jsonb_array_elements(admin_vendor_promos()) x
    where x ->> 'code' = 'FBE1')) = 'pending', 'a submission reads pending');

-- approving records who approved it
select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000001');
reset role;
select t_assert((select status from promos where id = 'fbe05000-0000-4000-8000-000000000001')
  = 'active', 'an approved code is live');
select t_assert((select approved_by from promos where id = 'fbe05000-0000-4000-8000-000000000001')
  = 'fbe00000-0000-4000-8000-000000000001', 'the approver is recorded');
select t_assert(exists (select 1 from audit_log
  where action = 'admin_approve_vendor_promo'
    and row_id = 'fbe05000-0000-4000-8000-000000000001'), 'the approval leaves an audit row');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000001"}', false);

-- and cannot be decided twice
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000001')$q$)
  = 'admin_promos:promo_not_pending', 'an approved code cannot be approved again');

-- a vendor code that also takes something off delivery is refused at approval:
-- 0040 prices the delivery half with no vendor check and 0105 books promo_cost
-- only for a platform-funded promo, so a live one would leave the order short
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000006')$q$)
  = 'admin_promos:promo_products_only', 'a vendor code that also discounts delivery cannot be approved');
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000007')$q$)
  = 'admin_promos:promo_products_only', 'a vendor free-delivery code cannot be approved');
reset role;
select t_assert((select status from promos where id = 'fbe05000-0000-4000-8000-000000000006')
  = 'pending', 'the refused code is still waiting, not live');
select t_assert((select approved_by from promos where id = 'fbe05000-0000-4000-8000-000000000007')
  is null, 'a refused code records no approver');
-- and because it never goes live it cannot discount delivery on anyone's cart,
-- including another vendor's
select t_assert(((price_promo('FBE6', 'fbe00000-0000-4000-8000-000000000003',
    '[{"vendor_id": "fbe01000-0000-4000-8000-00000000000b", "line_total": 5000}]'::jsonb,
    2500, 0) ->> 'valid')::boolean) is false,
  'a vendor delivery code cannot discount delivery on another vendor''s cart');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000001"}', false);

-- rejecting records the decision without naming an approver
select admin_reject_vendor_promo('fbe05000-0000-4000-8000-000000000003');
reset role;
select t_assert((select status from promos where id = 'fbe05000-0000-4000-8000-000000000003')
  = 'rejected', 'a rejected code is rejected');
select t_assert((select approved_by from promos where id = 'fbe05000-0000-4000-8000-000000000003')
  is null, 'a rejection names no approver');
select t_assert(exists (select 1 from audit_log
  where action = 'admin_reject_vendor_promo'
    and row_id = 'fbe05000-0000-4000-8000-000000000003'), 'the rejection leaves an audit row');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000001"}', false);

-- an ended submission cannot be approved, because nothing would honour it
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000003')$q$)
  = 'admin_promos:promo_not_pending', 'a decided code cannot be approved');
-- a draft was never submitted
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000004')$q$)
  = 'admin_promos:promo_not_pending', 'a draft was never submitted');
-- the platform's own codes are not the queue's to decide
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000005')$q$)
  = 'admin_promos:promo_not_vendor', 'a platform code is not decided here');
select t_assert(t_act_142($q$select admin_reject_vendor_promo('fbe05000-0000-4000-8000-000000000005')$q$)
  = 'admin_promos:promo_not_vendor', 'and not rejected here either');
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-0000000000ff')$q$)
  = 'admin_promos:promo_not_found', 'an unknown id says not found');

-- an ended submission that is still waiting is refused on its dates
reset role;
update promos set status = 'pending'
 where id = 'fbe05000-0000-4000-8000-000000000004';
update promos set expires_at = now() - interval '1 hour'
 where id = 'fbe05000-0000-4000-8000-000000000004';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbe00000-0000-4000-8000-000000000001"}', false);
select t_assert(t_act_142($q$select admin_approve_vendor_promo('fbe05000-0000-4000-8000-000000000004')$q$)
  = 'admin_promos:promo_expired', 'a submission whose last day passed cannot be approved');
select t_assert(t_act_142($q$select admin_reject_vendor_promo('fbe05000-0000-4000-8000-000000000004')$q$)
  = 'ok', 'it can still be rejected');

-- grants
select t_assert(has_function_privilege('authenticated', 'admin_vendor_promos()', 'execute'),
  'a signed-in session can call the queue');
select t_assert(has_function_privilege('authenticated',
  'admin_approve_vendor_promo(uuid)', 'execute'), 'a signed-in session can approve');
select t_assert(has_function_privilege('authenticated',
  'admin_reject_vendor_promo(uuid)', 'execute'), 'a signed-in session can reject');
select t_assert(not has_function_privilege('authenticated',
  'admin_vendor_promo_check(uuid)', 'execute'), 'the check stays uncallable');

reset role;
drop function t_codes_142();
drop function t_act_142(text);
rollback;
