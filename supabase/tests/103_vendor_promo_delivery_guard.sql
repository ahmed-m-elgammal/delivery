-- 0142: a vendor code cannot discount delivery.
-- Kept as a regression with the figures the review measured. With the guard
-- removed, a vendor one free-delivery code on a vendor two cart priced valid
-- true with discount_delivery 2500 of a 2500 fee, and the delivered order's
-- books came out 2500 short: vendor_food_due 10000, cash_collected 10000,
-- rider_earning 1875, platform_fee 625, against a no-code control of fee 2500,
-- total_payable 12500, cash_collected 12500. Nothing carries that 2500:
-- promo_cost is booked only for a platform-funded promo (0105, 0028, 0030) and
-- a vendor-funded promo puts only its products share into vendor_discount
-- (0040). This file fails if the guard is ever removed.
-- Runs as the authenticated role. Rolls back. Ids use the fb1 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb100000-0000-4000-8000-000000000001'),
  ('fb100000-0000-4000-8000-000000000002'),
  ('fb100000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb100000-0000-4000-8000-000000000001', 'google', true, 'Guard vendor', '01000000071'),
  ('fb100000-0000-4000-8000-000000000002', 'google', true, 'Guard admin', '01000000072'),
  ('fb100000-0000-4000-8000-000000000003', 'google', true, 'Guard customer', '01000000073');
insert into user_roles (user_id, role, status) values
  ('fb100000-0000-4000-8000-000000000002', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fb101000-0000-4000-8000-00000000000a', 'restaurant', 'guard-a',
   '{"ar": "أ", "en": "Guard One"}', 'active'),
  ('fb101000-0000-4000-8000-00000000000b', 'restaurant', 'guard-b',
   '{"ar": "ب", "en": "Guard Two"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb101000-0000-4000-8000-00000000000a', 'fb100000-0000-4000-8000-000000000001', 'owner');

-- vendor one's own free-delivery code, waiting for the admin
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('fb105000-0000-4000-8000-000000000001', 'FREEV1', 'vendor',
        'fb101000-0000-4000-8000-00000000000a', 'delivery_fee', 'free_delivery', null,
        now() - interval '1 day', now() + interval '10 days', 'pending', 'vendor');

create or replace function t_act_103(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_103(text) to authenticated;

-- the admin cannot make it live, and it stays pending
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb100000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_103($q$select admin_approve_vendor_promo('fb105000-0000-4000-8000-000000000001')$q$)
  = 'admin_promos:promo_products_only', 'a vendor free-delivery code cannot be approved');
reset role;
select t_assert((select status from promos where id = 'fb105000-0000-4000-8000-000000000001')
  = 'pending', 'the refused code is still waiting, not live');
select t_assert((select approved_by from promos where id = 'fb105000-0000-4000-8000-000000000001')
  is null, 'a refused code records no approver');

-- and it cannot price a delivery discount on another vendor's cart: with the
-- guard gone this answered valid true with discount_delivery 2500
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb100000-0000-4000-8000-000000000003"}', false);
select t_assert(((price_cart_promo('FREEV1',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000b", "line_total": 10000}]'::jsonb,
    2500, 0) ->> 'valid')::boolean) is false,
  'a vendor delivery code cannot discount delivery on another vendor''s cart');
-- the same holds on the vendor's own cart: the code never went live
select t_assert(((price_cart_promo('FREEV1',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000a", "line_total": 10000}]'::jsonb,
    2500, 0) ->> 'valid')::boolean) is false,
  'a refused vendor delivery code prices nothing on its own cart either');

-- the products path is untouched: a products-only vendor code discounts the
-- vendor's own items and never the fee
reset role;
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, approved_by, funded_by)
values ('fb105000-0000-4000-8000-000000000002', 'PROD1', 'vendor',
        'fb101000-0000-4000-8000-00000000000a', 'products', 'percent', 10,
        now() - interval '1 day', now() + interval '10 days', 'active',
        'fb100000-0000-4000-8000-000000000002', 'vendor');
select set_config('request.jwt.claims', '{"sub":"fb100000-0000-4000-8000-000000000003"}', false);
create temp table fb1_own as
  select price_cart_promo('PROD1',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000a", "line_total": 10000}]'::jsonb,
    2500, 0) as j;
create temp table fb1_other as
  select price_cart_promo('PROD1',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000b", "line_total": 10000}]'::jsonb,
    2500, 0) as j;
grant all on fb1_own, fb1_other to authenticated;
reset role;
select t_assert(((select j from fb1_own) ->> 'discount_products')::bigint = 1000,
  'a products-only vendor code discounts its own items');
select t_assert(((select j from fb1_own) ->> 'discount_delivery')::bigint = 0,
  'and never the delivery fee');
select t_assert(((select j from fb1_other) ->> 'discount_products')::bigint = 0,
  'another vendor''s items are not discounted');
select t_assert(((select j from fb1_other) ->> 'discount_delivery')::bigint = 0,
  'and their delivery fee is untouched');

-- a vendor delivery row that reached the table some other way (006, 008 and 017
-- all leave vendor rows behind) discounts nothing on another vendor's cart, and
-- nothing off its products either
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, approved_by, funded_by)
values ('fb105000-0000-4000-8000-000000000003', 'FREEV2', 'vendor',
        'fb101000-0000-4000-8000-00000000000a', 'delivery_fee', 'free_delivery', null,
        now() - interval '1 day', now() + interval '10 days', 'active',
        'fb100000-0000-4000-8000-000000000002', 'vendor');
-- and a platform free-delivery code, platform-wide on purpose: this is the case
-- the scope must not break
insert into promos (id, code, source, vendor_id, applies_to, discount_type, value,
                    starts_at, expires_at, status, funded_by)
values ('fb105000-0000-4000-8000-000000000004', 'PLATFREE', 'platform', null,
        'delivery_fee', 'free_delivery', null,
        now() - interval '1 day', now() + interval '10 days', 'active', 'platform');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb100000-0000-4000-8000-000000000003"}', false);
create temp table fb1_v_other as
  select price_cart_promo('FREEV2',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000b", "line_total": 10000}]'::jsonb,
    2500, 0) as j;
create temp table fb1_v_own as
  select price_cart_promo('FREEV2',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000a", "line_total": 10000}]'::jsonb,
    2500, 0) as j;
create temp table fb1_p_other as
  select price_cart_promo('PLATFREE',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000b", "line_total": 10000}]'::jsonb,
    2500, 0) as j;
create temp table fb1_p_own as
  select price_cart_promo('PLATFREE',
    '[{"vendor_id": "fb101000-0000-4000-8000-00000000000a", "line_total": 10000}]'::jsonb,
    2500, 0) as j;
grant all on fb1_v_other, fb1_v_own, fb1_p_other, fb1_p_own to authenticated;
reset role;
select t_assert(((select j from fb1_v_other) ->> 'valid')::boolean,
  'a vendor delivery row on another vendor''s cart answers valid');
select t_assert(((select j from fb1_v_other) ->> 'discount_delivery')::bigint = 0,
  'and takes nothing off that cart''s delivery');
select t_assert(((select j from fb1_v_other) ->> 'discount_products')::bigint = 0,
  'nor off its products');
select t_assert(((select j from fb1_v_own) ->> 'discount_delivery')::bigint = 2500,
  'on its own cart the fee is in scope');
select t_assert(((select j from fb1_p_other) ->> 'discount_delivery')::bigint = 2500,
  'a platform delivery code still discounts another vendor''s delivery');
select t_assert(((select j from fb1_p_own) ->> 'discount_delivery')::bigint = 2500,
  'and its own');

reset role;
drop table fb1_own;
drop table fb1_other;
drop table fb1_v_other;
drop table fb1_v_own;
drop table fb1_p_other;
drop table fb1_p_own;
drop function t_act_103(text);
rollback;
