-- 0067: the admin's platform promos. Creates, edits and switches a code, reads
-- it back, and proves the checkout engine agrees with the switch. Admin only,
-- platform only, and every check the form relies on. Rolls back. Ids use the
-- fe67 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe670000-0000-4000-8000-000000000001'),
  ('fe670000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fe670000-0000-4000-8000-000000000001', 'google', true, 'T60 Admin', '01000000601'),
  ('fe670000-0000-4000-8000-000000000002', 'google', true, 'T60 Customer', '01000000602');
insert into user_roles (user_id, role, status) values
  ('fe670000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe671000-0000-4000-8000-00000000000a', 'restaurant', 't60-a', '{"ar": "أ", "en": "A"}', 'active');

-- a vendor promo, which these functions must leave alone
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('fe672000-0000-4000-8000-00000000000a', 'VENDOR66', 'vendor',
        'fe671000-0000-4000-8000-00000000000a', 'products', 'percent', 10,
        now(), now() + interval '10 days', 'active', 'vendor');

create or replace function t_promo_msg(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

create or replace function t_fails_67(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;

grant execute on function t_promo_msg(text) to authenticated;
grant execute on function t_fails_67(text, text) to authenticated;

-- signed out: no session at all
select t_assert(t_promo_msg($q$select admin_promos_list()$q$) = 'admin_promos:not_signed_in',
  'signed out is refused');
-- anon cannot even call in
set role anon;
select t_assert(t_fails_67($q$select admin_promos_list()$q$, '42501'),
  'anon has no execute on the promo functions');
reset role;

-- a customer cannot touch the promos at all
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe670000-0000-4000-8000-000000000002"}', false);
select t_assert(t_promo_msg($q$select admin_promos_list()$q$) = 'admin_promos:not_admin',
  'a customer cannot read the promo list');
select t_assert(t_promo_msg($q$select admin_create_promo('NOPE66', 'products', 'percent', now() + interval '5 days', 10)$q$)
  = 'admin_promos:not_admin', 'a customer cannot create a promo');
select t_assert(t_promo_msg($q$select admin_update_promo('fe672000-0000-4000-8000-00000000000a', '{"value": 50}'::jsonb)$q$)
  = 'admin_promos:not_admin', 'a customer cannot edit a promo');
select t_assert(t_promo_msg($q$select admin_set_promo_active('fe672000-0000-4000-8000-00000000000a', false)$q$)
  = 'admin_promos:not_admin', 'a customer cannot switch a promo');

-- the admin's own session
select set_config('request.jwt.claims', '{"sub":"fe670000-0000-4000-8000-000000000001"}', false);

select admin_create_promo('WELCOME66', 'products', 'percent',
                          now() + interval '30 days', 15, 5000, 100);
select t_assert((select source from promos where code = 'WELCOME66') = 'platform',
  'a new promo is a platform promo');
select t_assert((select funded_by from promos where code = 'WELCOME66') = 'platform',
  'the platform funds it');
select t_assert((select status from promos where code = 'WELCOME66') = 'active',
  'a platform promo goes live at once');
select t_assert((select approved_by from promos where code = 'WELCOME66')
  = 'fe670000-0000-4000-8000-000000000001', 'the admin who created it is recorded');
select t_assert((select vendor_id from promos where code = 'WELCOME66') is null,
  'a platform promo has no vendor');
select t_assert((select total_limit from promos where code = 'WELCOME66') = 100,
  'the use limit is stored');

-- the checks the form leans on
select t_assert(t_promo_msg($q$select admin_create_promo('welcome66', 'products', 'percent', now() + interval '5 days', 10)$q$)
  = 'admin_promos:promo_code_taken', 'a code is unique whatever its case');
select t_assert(t_promo_msg($q$select admin_create_promo('ab', 'products', 'percent', now() + interval '5 days', 10)$q$)
  = 'admin_promos:promo_code_invalid', 'a short code is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('BAD CODE', 'products', 'percent', now() + interval '5 days', 10)$q$)
  = 'admin_promos:promo_code_invalid', 'a code with a space is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66A', 'everything', 'percent', now() + interval '5 days', 10)$q$)
  = 'admin_promos:promo_applies_invalid', 'a promo must say what it discounts');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66B', 'products', 'bogus', now() + interval '5 days', 10)$q$)
  = 'admin_promos:promo_type_invalid', 'an unknown type is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66C', 'products', 'percent', now() + interval '5 days', 150)$q$)
  = 'admin_promos:promo_value_invalid', 'a percent over 100 is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66D', 'products', 'percent', now() + interval '5 days')$q$)
  = 'admin_promos:promo_value_invalid', 'a percent without a value is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66E', 'products', 'fixed', now() + interval '5 days', 1250.5)$q$)
  = 'admin_promos:promo_value_invalid', 'a fixed discount is whole piasters');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66F', 'delivery_fee', 'free_delivery', now() + interval '5 days', 500)$q$)
  = 'admin_promos:promo_value_invalid', 'free delivery carries no value');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66G', 'products', 'percent', now(), 10, null, null, now() + interval '5 days')$q$)
  = 'admin_promos:promo_dates_invalid', 'a promo cannot end before it starts');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66H', 'products', 'percent', now() + interval '5 days', 10, null, null, null, 'sometimes')$q$)
  = 'admin_promos:promo_reuse_invalid', 'an unknown reuse mode is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66I', 'products', 'percent', now() + interval '5 days', 10, -1)$q$)
  = 'admin_promos:promo_max_discount_invalid', 'a negative max discount is refused');
select t_assert(t_promo_msg($q$select admin_create_promo('OK66J', 'products', 'percent', now() + interval '5 days', 10, null, 0)$q$)
  = 'admin_promos:promo_limit_invalid', 'a use limit below one is refused');
select t_assert((select count(*) from promos where code like 'OK66%') = 0,
  'a refused create writes no row');

-- free delivery, and a code that starts later
select admin_create_promo('FREEDEL66', 'delivery_fee', 'free_delivery', now() + interval '7 days');
select t_assert((select value from promos where code = 'FREEDEL66') is null,
  'free delivery stores no value');
select admin_create_promo('SOON66', 'products', 'fixed', now() + interval '10 days',
                          1000, null, null, now() + interval '2 days');
select t_assert((select e ->> 'state' from jsonb_array_elements(admin_promos_list()) e
                  where e ->> 'code' = 'SOON66') = 'scheduled',
  'a promo that starts later reads scheduled');
select t_assert((select e ->> 'state' from jsonb_array_elements(admin_promos_list()) e
                  where e ->> 'code' = 'WELCOME66') = 'live', 'a running promo reads live');
select t_assert((select (e ->> 'uses')::int from jsonb_array_elements(admin_promos_list()) e
                  where e ->> 'code' = 'WELCOME66') = 0, 'with no uses yet');
select t_assert((select e ->> 'discountType' from jsonb_array_elements(admin_promos_list()) e
                  where e ->> 'code' = 'WELCOME66') = 'percent', 'the list says how it discounts');
select t_assert(not exists (select 1 from jsonb_array_elements(admin_promos_list()) e
                             where e ->> 'code' = 'VENDOR66'),
  'a vendor promo is not on the platform list');

-- edits
select admin_update_promo((select id from promos where code = 'WELCOME66'),
                          '{"value": 20, "max_discount": null}'::jsonb);
select t_assert((select value from promos where code = 'WELCOME66') = 20,
  'the edit changes the percent');
select t_assert((select max_discount from promos where code = 'WELCOME66') is null,
  'a null in the patch clears the cap');
select t_assert(exists (select 1 from promos
                        where code = 'WELCOME66' and value = 20),
  'a patch that leaves the code alone keeps it');
select t_assert(t_promo_msg($q$select admin_update_promo((select id from promos where code = 'WELCOME66'), '{"percent": 30}'::jsonb)$q$)
  = 'admin_promos:promo_field_unknown', 'an unknown field is refused');
select t_assert(t_promo_msg($q$select admin_update_promo((select id from promos where code = 'WELCOME66'), '{"expires_at": null}'::jsonb)$q$)
  = 'admin_promos:promo_dates_invalid', 'a promo must keep an end');
select t_assert(t_promo_msg($q$select admin_update_promo((select id from promos where code = 'WELCOME66'), '{"value": "lots"}'::jsonb)$q$)
  = 'admin_promos:promo_value_invalid', 'a value that is not a number is refused');
select t_assert(t_promo_msg($q$select admin_update_promo((select id from promos where code = 'WELCOME66'), '{"code": "FREEDEL66"}'::jsonb)$q$)
  = 'admin_promos:promo_code_taken', 'an edit cannot take another promo''s code');
select t_assert(t_promo_msg($q$select admin_update_promo('fe672000-0000-4000-8000-00000000000a', '{"value": 50}'::jsonb)$q$)
  = 'admin_promos:promo_not_platform', 'a vendor promo is not editable here');
select t_assert(t_promo_msg($q$select admin_update_promo('fe67ffff-0000-4000-8000-0000000000ff', '{"value": 5}'::jsonb)$q$)
  = 'admin_promos:promo_not_found', 'an unknown promo is refused');
select t_assert((select value from promos where code = 'VENDOR66') = 10,
  'the vendor promo is untouched');

-- the switch
select admin_set_promo_active((select id from promos where code = 'WELCOME66'), false);
select t_assert((select status from promos where code = 'WELCOME66') = 'draft',
  'switching off puts it back to draft');
select t_assert((select e ->> 'state' from jsonb_array_elements(admin_promos_list()) e
                  where e ->> 'code' = 'WELCOME66') = 'off', 'and the list reads off');

reset role;
-- the checkout engine agrees with the switch
select t_assert((price_promo('WELCOME66', 'fe670000-0000-4000-8000-000000000002',
    '[{"vendor_id": "fe671000-0000-4000-8000-00000000000a", "line_total": 10000}]'::jsonb,
    2500)) ->> 'error' = 'not_found',
  'a switched-off code no longer prices a cart');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe670000-0000-4000-8000-000000000001"}', false);
select admin_set_promo_active((select id from promos where code = 'WELCOME66'), true);
reset role;
select t_assert((price_promo('WELCOME66', 'fe670000-0000-4000-8000-000000000002',
    '[{"vendor_id": "fe671000-0000-4000-8000-00000000000a", "line_total": 10000}]'::jsonb,
    2500)) ->> 'discount_products' = '2000',
  'switched on it takes 20 percent of the products');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe670000-0000-4000-8000-000000000001"}', false);

-- a code whose period has passed cannot be switched on
select admin_create_promo('GONE66', 'products', 'percent', now() - interval '1 day',
                          10, null, null, now() - interval '5 days');
select t_assert(t_promo_msg($q$select admin_set_promo_active((select id from promos where code = 'GONE66'), true)$q$)
  = 'admin_promos:promo_expired', 'an ended promo cannot be switched on');
select t_assert((select e ->> 'state' from jsonb_array_elements(admin_promos_list()) e
                  where e ->> 'code' = 'GONE66') = 'ended', 'and it reads ended');
select t_assert(t_promo_msg($q$select admin_set_promo_active('fe672000-0000-4000-8000-00000000000a', false)$q$)
  = 'admin_promos:promo_not_platform', 'a vendor promo is not switched here');

-- every write is in the audit log
select t_assert((select count(*) from audit_log
                  where action = 'admin_create_promo'
                    and actor_id = 'fe670000-0000-4000-8000-000000000001') = 4,
  'every create is in the audit log');
select t_assert((select count(*) from audit_log
                  where action = 'admin_update_promo'
                    and actor_id = 'fe670000-0000-4000-8000-000000000001') = 1,
  'the edit is in the audit log');
select t_assert((select count(*) from audit_log
                  where action = 'admin_set_promo_active'
                    and actor_id = 'fe670000-0000-4000-8000-000000000001') = 2,
  'both switches are in the audit log');

reset role;
rollback;
