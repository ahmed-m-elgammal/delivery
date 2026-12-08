-- 0143: a vendor creating its own promo code.
-- It lands as a draft owned by the caller's vendor, never live, and it is
-- products-only: the delivery shapes 0142 refuses at approval are refused here
-- too. It then travels the same path as any other vendor code: switch on to
-- submit, admin approves. The admin's own validator decides what a valid code
-- is. Runs as the
-- authenticated role. Rolls back. Ids use the fbf prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fbf00000-0000-4000-8000-000000000001'),
  ('fbf00000-0000-4000-8000-000000000002'),
  ('fbf00000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fbf00000-0000-4000-8000-000000000001', 'google', true, 'Create vendor A', '01000000061'),
  ('fbf00000-0000-4000-8000-000000000002', 'google', true, 'Create vendor B', '01000000062'),
  ('fbf00000-0000-4000-8000-000000000003', 'google', true, 'Create customer', '01000000063');
insert into vendors (id, type_code, slug, name, status) values
  ('fbf01000-0000-4000-8000-00000000000a', 'restaurant', 'create-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fbf01000-0000-4000-8000-00000000000b', 'restaurant', 'create-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fbf02000-0000-4000-8000-00000000000a', 'fbf01000-0000-4000-8000-00000000000a', 'main', 20),
  ('fbf02000-0000-4000-8000-00000000000b', 'fbf01000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fbf01000-0000-4000-8000-00000000000a', 'fbf00000-0000-4000-8000-000000000001', 'owner'),
  ('fbf01000-0000-4000-8000-00000000000b', 'fbf00000-0000-4000-8000-000000000002', 'owner');
-- a platform code that already holds the name the vendor will try to take
insert into promos (code, source, applies_to, discount_type, value, starts_at,
                    expires_at, status, funded_by)
values ('TAKEN1', 'platform', 'products', 'percent', 5,
        now() - interval '1 day', now() + interval '10 days', 'active', 'platform');

create or replace function t_act_143(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_143(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbf00000-0000-4000-8000-000000000001"}', false);

-- the happy path: a draft owned by this vendor, not live, not approved
create temp table fbf_new as
  select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE1',
                             'percent', 'products', 15,
                             now() + interval '1 day', now() + interval '30 days') as id;
grant all on fbf_new to authenticated;
reset role;
select t_assert((select source from promos where id = (select id from fbf_new)) = 'vendor',
  'the code is a vendor code');
select t_assert((select vendor_id from promos where id = (select id from fbf_new))
  = 'fbf01000-0000-4000-8000-00000000000a', 'it belongs to the vendor that asked');
select t_assert((select funded_by from promos where id = (select id from fbf_new)) = 'vendor',
  'the vendor funds it');
select t_assert((select status from promos where id = (select id from fbf_new)) = 'draft',
  'a new vendor code is a draft, never live');
select t_assert((select approved_by from promos where id = (select id from fbf_new)) is null,
  'the vendor does not approve its own code');
select t_assert((select value from promos where id = (select id from fbf_new)) = 15,
  'the discount is stored');
select t_assert(exists (select 1 from audit_log
  where action = 'vendor_create_promo' and row_id = (select id from fbf_new)::text),
  'creating a code leaves an audit row');

-- and it then travels the normal path: submitted by the vendor, approved by the admin
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbf00000-0000-4000-8000-000000000001"}', false);
select vendor_set_promo_active((select id from fbf_new), true);
reset role;
select t_assert((select status from promos where id = (select id from fbf_new)) = 'pending',
  'the vendor submits the new code');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbf00000-0000-4000-8000-000000000001"}', false);

-- refusals, in the vendor's own error family
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'ab', 'percent', 'products', 10, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_code_invalid', 'a code shorter than three characters is refused');
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE2', 'percent', 'products', 0, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_value_invalid', 'a zero percent is refused');
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE2', 'percent', 'products', 10, now() + interval '5 days', now() + interval '1 day')$q$)
  = 'vendor_promo:promo_dates_invalid', 'an end before the start is refused');
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE2', 'half_off', 'products', 10, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_type_invalid', 'an unknown discount type is refused');
-- a vendor code is products-only: the shapes the approval guard refuses are
-- refused here too, so a vendor cannot mint one and wait on an admin click
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE5', 'free_delivery', 'delivery_fee', null, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_products_only', 'a free-delivery code is refused');
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE5', 'fixed', 'delivery_fee', 500, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_products_only', 'a fixed amount off delivery is refused');
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE5', 'percent', 'both', 20, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_products_only', 'a code that also discounts delivery is refused');
reset role;
select t_assert(not exists (select 1 from promos where code = 'NEWCODE5'),
  'a refused code is not written at all');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fbf00000-0000-4000-8000-000000000001"}', false);
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'TAKEN1', 'percent', 'products', 10, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:promo_code_taken', 'a code another offer already uses is refused');
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000b', 'NEWCODE3', 'percent', 'products', 10, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:not_your_promo', 'another vendor''s branch is refused');

-- a customer and a signed-out session get nothing
select set_config('request.jwt.claims', '{"sub":"fbf00000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE4', 'percent', 'products', 10, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:not_your_promo', 'a customer cannot create a vendor code');
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_act_143($q$select vendor_create_promo('fbf02000-0000-4000-8000-00000000000a', 'NEWCODE4', 'percent', 'products', 10, now(), now() + interval '5 days')$q$)
  = 'vendor_promo:not_signed_in', 'no subject is not signed in');

-- grants
select t_assert(not has_function_privilege('anon',
  'vendor_create_promo(uuid, text, text, text, numeric, timestamptz, timestamptz)', 'execute'),
  'anon cannot create a vendor code');
select t_assert(has_function_privilege('authenticated',
  'vendor_create_promo(uuid, text, text, text, numeric, timestamptz, timestamptz)', 'execute'),
  'a signed-in session can call it');

reset role;
drop table fbf_new;
drop function t_act_143(text);
rollback;
